// Play tab: pick a bot, play the game, then review it.
import CoachCore
import SwiftUI

struct PlayTab: View {
  @Environment(AppModel.self) private var app
  @State private var game: PlayModel?

  var body: some View {
    Group {
      if let game {
        GameView(model: game) { self.game = nil }
      } else {
        PlaySetupView { elo, side in
          let g = PlayModel(elo: elo, you: side)
          game = g
        }
      }
    }
    .onAppear {
      if game == nil, let saved = app.library.loadCurrent(), saved.result == "*" {
        game = PlayModel(resume: saved)
      }
    }
  }
}

struct PlaySetupView: View {
  @Environment(AppModel.self) private var app
  var onStart: (Int, Side) -> Void
  @State private var elo: Double = 800
  @State private var color = "white"

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xl) {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
          Text("Bot strength").captionStyle()
          HStack(alignment: .firstTextBaseline) {
            Text(String(Int(elo)))
              .font(Theme.Font.numberXL)
              .foregroundStyle(Theme.ink)
              .contentTransition(.numericText())
            Text(Bot.describe(Int(elo)))
              .font(Theme.Font.headline)
              .foregroundStyle(Theme.inkSoft)
          }
          Slider(value: $elo, in: Double(Bot.minElo)...Double(Bot.maxElo), step: 50)
            .accessibilityIdentifier("strength")
          HStack {
            Text(String(Bot.minElo)).captionStyle()
            Spacer()
            Text(verbatim: "Your rating \(app.profile.rating)").captionStyle()
            Spacer()
            Text(String(Bot.maxElo)).captionStyle()
          }
        }
        .card()

        VStack(alignment: .leading, spacing: Theme.Space.xs) {
          Text("You play").captionStyle()
          SegmentedControl(
            options: [("White", "white"), ("Random", "random"), ("Black", "black")], selection: $color)
        }

        Text("Hints and takebacks are always there. Using them makes the game unrated.")
          .font(Theme.Font.callout)
          .foregroundStyle(Theme.inkSoft)

        PrimaryButton("Start game", systemImage: "play.fill") {
          app.profile.lastBotElo = Int(elo)
          app.profile.lastColor = color
          app.saveProfile()
          let side: Side = color == "random" ? (Bool.random() ? .white : .black) : (color == "white" ? .white : .black)
          onStart(Int(elo), side)
        }
        .accessibilityIdentifier("startGame")
      }
      .padding(.top, Theme.Space.m)
      .screen()
    }
    .background(Theme.ground.ignoresSafeArea())
    .navigationTitle("Play a bot")
    .onAppear {
      elo = Double(app.profile.lastBotElo)
      color = app.profile.lastColor
    }
  }
}

struct GameView: View {
  @Environment(AppModel.self) private var app
  @Bindable var model: PlayModel
  var onClose: () -> Void
  @State private var confirmResign = false
  @State private var finished: GameRecord?
  @State private var reviewing: GameRecord?

  var body: some View {
    VStack(spacing: Theme.Space.s) {
      player(name: "Bot", detail: "\(model.elo), \(Bot.describe(model.elo))", active: model.thinking)
      BoardView(
        pieces: model.rules.pieces,
        orientation: model.you,
        lastMove: model.lastMove,
        selected: model.selected,
        targets: model.targets,
        check: model.checkSquare,
        arrows: model.hint.map { [BoardArrow(from: $0.from, to: $0.to, style: .best)] } ?? [],
        interactive: model.yourTurn,
        onTap: model.tap,
        onDrop: model.drop
      )
      .accessibilityIdentifier("board")
      player(name: "You", detail: "\(app.profile.rating)", active: model.yourTurn)
      moveStrip
      Spacer(minLength: 0)
      if let g = finished {
        resultCard(g)
      } else {
        toolbar
      }
    }
    .padding(.top, Theme.Space.xs)
    .padding(.bottom, Theme.Space.s)
    .screen()
    .navigationTitle(model.isOver ? "Game over" : "Playing")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear { model.begin() }
    .onChange(of: model.isOver) { _, over in
      if over, finished == nil {
        let g = model.finalize(in: app)
        finished = g
        app.startReview(g.id)  // review runs in the background while you look at the result
      }
    }
    .onChange(of: finished.flatMap { reviewed($0) } != nil) { _, done in
      // the background review just finished: open it
      if done, let g = finished, reviewing == nil { reviewing = g }
    }
    .navigationDestination(item: $reviewing) { g in
      ReviewLoader(gameID: g.id)
    }
    .confirmationDialog("Resign this game?", isPresented: $confirmResign, titleVisibility: .visible) {
      Button("Resign", role: .destructive) { model.resign() }
    }
  }

  private func player(name: String, detail: String, active: Bool) -> some View {
    HStack(spacing: Theme.Space.xs) {
      Text(name).font(Theme.Font.headline).foregroundStyle(Theme.ink)
      Text(detail).font(Theme.Font.callout).foregroundStyle(Theme.inkSoft)
      Spacer()
      if active && !model.isOver {
        Text(name == "Bot" ? "Thinking" : "Your move")
          .font(Theme.Font.caption)
          .foregroundStyle(Theme.accent)
          .accessibilityIdentifier(name == "Bot" ? "botThinking" : "yourMove")
      }
    }
    .frame(minHeight: 28)
  }

  private var moveStrip: some View {
    ScrollViewReader { proxy in
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 4) {
          ForEach(Array(model.history.enumerated()), id: \.offset) { i, m in
            Text(m.side == .white ? "\(i / 2 + 1). \(m.san)" : m.san)
              .font(Theme.Font.moveText)
              .foregroundStyle(i == model.history.count - 1 ? Theme.ink : Theme.inkSoft)
              .padding(.horizontal, 8)
              .padding(.vertical, 4)
              .background(i == model.history.count - 1 ? Theme.accentSoft : .clear, in: Capsule())
              .id(i)
          }
        }
      }
      .frame(height: 30)
      .onChange(of: model.history.count) { _, n in withAnimation { proxy.scrollTo(n - 1, anchor: .trailing) } }
    }
  }

  private var toolbar: some View {
    HStack(spacing: Theme.Space.xs) {
      toolButton("Resign", "flag") { confirmResign = true }
        .disabled(model.history.isEmpty)
      toolButton("Takeback", "arrow.uturn.backward") { model.takeback() }
        .disabled(model.history.isEmpty || model.thinking)
      toolButton("Hint", "lightbulb") { model.showHint() }
        .disabled(!model.yourTurn)
        .accessibilityIdentifier("hint")
    }
  }

  private func toolButton(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 2) {
        Image(systemName: icon).font(.system(size: 18, weight: .semibold))
        Text(title).font(Theme.Font.caption)
      }
      .frame(maxWidth: .infinity, minHeight: 56)
    }
    .buttonStyle(.secondary)
    .accessibilityIdentifier(title.lowercased())
  }

  private func reviewed(_ g: GameRecord) -> GameRecord? { app.games.first { $0.id == g.id && $0.review != nil } }

  private func resultCard(_ g: GameRecord) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      HStack(alignment: .firstTextBaseline) {
        Text(model.resultText)
          .font(Theme.Font.title)
          .foregroundStyle(g.outcome == .win ? Theme.win : g.outcome == .loss ? Theme.loss : Theme.ink)
          .accessibilityIdentifier("result")
        Spacer()
        if let before = g.ratingBefore, let after = g.ratingAfter {
          let d = after - before
          Text(d >= 0 ? "+\(d)" : "\(d)")
            .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
            .foregroundStyle(d >= 0 ? Theme.win : Theme.loss)
        } else {
          Text("Unrated").captionStyle()
        }
      }
      if let p = app.reviewProgress[g.id] {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
          ProgressView(value: Double(p.done), total: Double(max(p.total, 1))).tint(Theme.accent)
          Text("Reviewing your game, move \(min(p.done / 2 + 1, p.total / 2 + 1)) of \(p.total / 2 + 1)")
            .font(Theme.Font.callout)
            .foregroundStyle(Theme.inkSoft)
            .monospacedDigit()
        }
      } else if let acc = reviewed(g)?.review?.accuracy(g.you ?? .white) {
        Text(String(format: "Accuracy %.1f%%", acc))
          .font(Theme.Font.headline.monospacedDigit())
          .foregroundStyle(Theme.ink)
      }
      PrimaryButton("Review game", systemImage: "chart.xyaxis.line") { reviewing = g }
        .accessibilityIdentifier("reviewGame")
      Button("New game") { onClose() }
        .buttonStyle(.secondary)
    }
    .card(padding: Theme.Space.l)
  }
}
