// Rated puzzles from the bundled lichess database, plus your own blunders.
import CoachCore
import SwiftUI

@MainActor @Observable
final class PuzzleModel {
  var run: PuzzleRun?
  var selected: String?
  var result: (solved: Bool, delta: Int)?
  var showSolution = false
  var recent: [Bool] = []
  private var failedOnce = false

  var targets: Set<String> { selected.map { Set(run?.rules.targets(from: $0) ?? []) } ?? [] }

  func load(_ app: AppModel) {
    result = nil
    showSolution = false
    selected = nil
    failedOnce = false
    guard let db = app.puzzles,
      let p = db.next(rating: app.profile.puzzleRating, theme: app.profile.puzzleTheme, exclude: Set(app.profile.seenPuzzles)),
      var r = PuzzleRun(p)
    else {
      run = nil
      return
    }
    run = r
    Task {
      try? await Task.sleep(for: .milliseconds(500))
      r.start()
      if run?.puzzle.id == p.id {
        run = r
        Haptics.drop()
      }
    }
  }

  func tap(_ sq: String, app: AppModel) {
    guard let run, run.step > 0, result == nil || result?.solved == false else { return }
    if let s = selected, s != sq, run.rules.targets(from: s).contains(sq) {
      attempt(from: s, to: sq, app: app)
    } else if let p = run.rules.piece(at: sq), p.side == run.puzzle.you {
      selected = selected == sq ? nil : sq
      Haptics.pickUp()
    } else {
      selected = nil
    }
  }

  func drop(_ from: String, _ to: String, app: AppModel) {
    guard let run, run.step > 0, run.rules.targets(from: from).contains(to) else { return }
    attempt(from: from, to: to, app: app)
  }

  private func attempt(from: String, to: String, app: AppModel) {
    guard var r = run, result == nil else { return }
    selected = nil
    let promo = r.rules.isPromotion(from: from, to: to) ? "q" : ""
    let reply = r.attempt(from + to + promo)
    run = r
    switch r.feedback {
    case .wrong:
      Haptics.wrong()
      if !failedOnce {
        failedOnce = true
        result = (false, app.recordPuzzle(r.puzzle, solved: false))
        recent.append(false)
      } else {
        result = (false, 0)
      }
    case .solved:
      Haptics.solved()
      if !failedOnce {
        result = (true, app.recordPuzzle(r.puzzle, solved: true))
        recent.append(true)
      } else {
        result = (true, 0)
      }
    case .correct:
      Haptics.drop()
      if reply != nil {
        Task {
          try? await Task.sleep(for: .milliseconds(400))
          guard var r2 = run else { return }
          r2.playReply()
          run = r2
          Haptics.drop()
        }
      }
    case .playing:
      break
    }
    if recent.count > 10 { recent.removeFirst() }
  }

  func retry() {
    guard var r = run else { return }
    r.retry()
    run = r
    result = nil
  }
}

struct PuzzlesView: View {
  @Environment(AppModel.self) private var app
  @State private var model = PuzzleModel()

  var body: some View {
    @Bindable var app = app
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        HStack(alignment: .firstTextBaseline) {
          Text(String(app.profile.puzzleRating))
            .font(Theme.Font.numberXL)
            .foregroundStyle(Theme.accent)
            .accessibilityIdentifier("puzzleRating")
          Text("puzzle rating").captionStyle()
          Spacer()
          HStack(spacing: 4) {
            ForEach(Array(model.recent.enumerated()), id: \.offset) { _, ok in
              Circle().fill(ok ? Theme.win : Theme.loss).frame(width: 8, height: 8)
            }
          }
        }
        themes
        if let run = model.run {
          BoardView(
            pieces: run.rules.pieces,
            orientation: run.puzzle.you,
            lastMove: run.lastMove.map { ($0.from, $0.to) },
            selected: model.selected,
            targets: model.targets,
            arrows: model.showSolution
              ? run.solutionMove.map { [BoardArrow(from: String($0.prefix(2)), to: String($0.dropFirst(2).prefix(2)), style: .best)] } ?? []
              : [],
            interactive: model.result == nil,
            onTap: { model.tap($0, app: app) },
            onDrop: { model.drop($0, $1, app: app) }
          )
          .accessibilityIdentifier("puzzleBoard")
          Text(prompt(run))
            .font(Theme.Font.headline)
            .foregroundStyle(Theme.ink)
          if let r = model.result {
            PuzzleResultCard(
              solved: r.solved, ratingDelta: r.delta,
              onNext: { model.load(app) },
              onRetry: r.solved ? nil : { model.retry() },
              onSolution: r.solved ? nil : { model.retry(); model.showSolution = true })
          } else {
            HStack(spacing: Theme.Space.xs) {
              Button { model.showSolution = true } label: { Label("Hint", systemImage: "lightbulb") }
                .buttonStyle(.secondary)
              Button { model.load(app) } label: { Label("Skip", systemImage: "forward") }
                .buttonStyle(.secondary)
            }
          }
          Text(verbatim: "Puzzle \(run.puzzle.id), rated \(run.puzzle.rating), from lichess.org")
            .font(Theme.Font.caption)
            .foregroundStyle(Theme.inkFaint)
        } else {
          ContentUnavailableView(
            "No puzzles here", systemImage: "puzzlepiece",
            description: Text(app.puzzles == nil ? "The puzzle library is missing from this build." : "Try another theme."))
        }
      }
      .padding(.top, Theme.Space.xs)
      .padding(.bottom, Theme.Space.xl)
      .screen()
    }
    .background(Theme.ground.ignoresSafeArea())
    .navigationTitle("Puzzles")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        NavigationLink { BlundersView() } label: { Label("Your blunders", systemImage: "exclamationmark.arrow.circlepath") }
      }
    }
    .onAppear { if model.run == nil { model.load(app) } }
    .onChange(of: app.profile.puzzleTheme) { _, _ in
      app.saveProfile()
      model.load(app)
    }
  }

  private var themes: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: Theme.Space.xs) {
        ForEach(PuzzleTheme.all) { t in
          let on = app.profile.puzzleTheme == t.id
          Button { app.profile.puzzleTheme = t.id } label: {
            Text(t.name)
              .font(Theme.Font.callout.weight(on ? .semibold : .regular))
              .foregroundStyle(on ? Theme.onAccent : Theme.ink)
              .padding(.horizontal, 14)
              .frame(minHeight: 36)
              .background(on ? Theme.accent : Theme.surfaceSunk, in: Capsule())
          }
          .buttonStyle(.plain)
        }
      }
    }
  }

  private func prompt(_ run: PuzzleRun) -> String {
    if run.step == 0 { return "\(run.puzzle.you.opposite.name) moves…" }
    switch run.feedback {
    case .solved: return "Solved."
    case .wrong: return "That's not it."
    case .correct: return "Good. Keep going."
    case .playing: return "\(run.puzzle.you.name) to move. Find the best move."
    }
  }
}

// MARK: - Your own blunders

struct BlundersView: View {
  @Environment(AppModel.self) private var app

  var body: some View {
    List {
      let open = app.blunders.filter { !$0.solved }
      let fixed = app.blunders.filter(\.solved)
      if app.blunders.isEmpty {
        ContentUnavailableView(
          "No blunders saved yet", systemImage: "checkmark.seal",
          description: Text("Review a game and your mistakes land here as puzzles."))
          .listRowBackground(Color.clear)
      }
      if !open.isEmpty {
        Section("To fix") { ForEach(open) { row($0) } }
      }
      if !fixed.isEmpty {
        Section("Fixed") { ForEach(fixed) { row($0) } }
      }
    }
    .scrollContentBackground(.hidden)
    .background(Theme.ground)
    .navigationTitle("Your blunders")
  }

  private func row(_ b: BlunderPuzzle) -> some View {
    NavigationLink { BlunderSolveView(puzzle: b) } label: {
      HStack(spacing: Theme.Space.s) {
        BoardView(pieces: Rules(fen: b.fen)?.pieces ?? [], orientation: b.fen.contains(" w ") ? .white : .black,
                  showCoordinates: false, interactive: false)
          .frame(width: 56, height: 56)
        VStack(alignment: .leading, spacing: 2) {
          Text("You played \(b.moveLabel)").font(Theme.Font.headline).foregroundStyle(Theme.ink)
          Text("vs \(b.opponent)").font(Theme.Font.callout).foregroundStyle(Theme.inkSoft)
        }
        Spacer()
        ClassificationBadge(kind: b.cls, size: 22)
      }
    }
    .listRowBackground(Theme.surface)
  }
}

/// Find the better move in a position from your own game. Any move the engine rates
/// almost as well as its best move counts.
struct BlunderSolveView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.dismiss) private var dismiss
  let puzzle: BlunderPuzzle
  @State private var rules: Rules?
  @State private var selected: String?
  @State private var last: (from: String, to: String)?
  @State private var state: Feedback = .thinking
  @State private var showAnswer = false
  enum Feedback { case thinking, playing, checking, solved, wrong }

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      HStack(spacing: Theme.Space.s) {
        ClassificationBadge(kind: puzzle.cls, size: 32)
        VStack(alignment: .leading, spacing: 2) {
          Text("You played \(puzzle.moveLabel) here")
            .font(Theme.Font.headline)
            .foregroundStyle(Theme.ink)
          Text(verbatim: "\(puzzle.cls.title) vs \(puzzle.opponent), \(friendlyDate(puzzle.date))")
            .captionStyle()
        }
        Spacer(minLength: 0)
      }
      .card()
      Text(state == .solved ? "Fixed." : "Find a better move.")
        .font(Theme.Font.title)
        .foregroundStyle(Theme.ink)
      if let rules {
        BoardView(
          pieces: rules.pieces,
          orientation: rules.sideToMove,
          lastMove: last,
          selected: selected,
          targets: selected.map { Set(rules.targets(from: $0)) } ?? [],
          arrows: showAnswer
            ? [BoardArrow(from: String(puzzle.bestUci.prefix(2)), to: String(puzzle.bestUci.dropFirst(2).prefix(2)), style: .best)]
            : [],
          interactive: state == .playing,
          onTap: tap,
          onDrop: { attempt($0, $1) }
        )
      }
      Group {
        switch state {
        case .solved: Label("That's it. Fixed.", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.win)
        case .wrong: Label("Not quite. Try again.", systemImage: "xmark.circle.fill").foregroundStyle(Theme.loss)
        case .checking: Label("Checking…", systemImage: "hourglass").foregroundStyle(Theme.inkSoft)
        default: EmptyView()
        }
      }
      .font(Theme.Font.headline)
      if state == .solved {
        PrimaryButton("Done") { dismiss() }
      } else {
        Button { showAnswer = true } label: { Label("Show answer", systemImage: "lightbulb") }
          .buttonStyle(.secondary)
          .disabled(showAnswer)
      }
      Spacer(minLength: 0)
    }
    .padding(.vertical, Theme.Space.s)
    .screen()
    .navigationTitle("Fix your blunder")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear {
      rules = Rules(fen: puzzle.fen)
      state = .playing
    }
  }

  private func tap(_ sq: String) {
    guard state == .playing, let rules else { return }
    if let s = selected, s != sq, rules.targets(from: s).contains(sq) {
      attempt(s, sq)
    } else if rules.piece(at: sq)?.side == rules.sideToMove {
      selected = sq
      Haptics.pickUp()
    } else {
      selected = nil
    }
  }

  private func attempt(_ from: String, _ to: String) {
    guard state == .playing, var r = rules, r.targets(from: from).contains(to) else { return }
    selected = nil
    let uci = from + to + (r.isPromotion(from: from, to: to) ? "q" : "")
    let base = Rules(fen: puzzle.fen)!
    guard r.play(uci) != nil else { return }
    rules = r
    last = (from, to)
    Haptics.drop()
    if uci == puzzle.bestUci {
      solved()
      return
    }
    state = .checking
    Task {
      // compare your move with the engine's best: within 3% winning chances counts
      let mine = try? await StockfishEngine.shared.search(SearchRequest(fen: r.fen, movetime: 400))
      let best = try? await StockfishEngine.shared.search(SearchRequest(fen: base.fen, movetime: 400))
      let me = base.sideToMove
      func win(_ s: Score?) -> Double { let w = Analysis.winPercent(s ?? .cp(0)); return me == .white ? w : 100 - w }
      if let mine, let best, win(best.score) - win(mine.score) < 3 {
        solved()
      } else {
        state = .wrong
        Haptics.wrong()
        app.markBlunder(puzzle.id, solved: false)
        try? await Task.sleep(for: .milliseconds(900))
        rules = base
        last = nil
        state = .playing
      }
    }
  }

  private func solved() {
    state = .solved
    Haptics.solved()
    app.markBlunder(puzzle.id, solved: true)
  }
}
