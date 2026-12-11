// History of your games, PGN import, and About.
import CoachCore
import SwiftUI
import UIKit

struct HistoryView: View {
  @Environment(AppModel.self) private var app
  @State private var importing = false
  @State private var opened: GameRecord?

  var body: some View {
    List {
      if app.games.isEmpty {
        ContentUnavailableView(
          "No games yet", systemImage: "clock",
          description: Text("Play the bot, or paste a PGN from any site to review it."))
          .listRowBackground(Color.clear)
      }
      ForEach(app.games) { g in
        NavigationLink { ReviewLoader(gameID: g.id) } label: { row(g) }
          .listRowBackground(Theme.surface)
      }
      .onDelete { idx in app.delete(idx.map { app.games[$0].id }) }
    }
    .scrollContentBackground(.hidden)
    .background(Theme.ground)
    .navigationTitle("History")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button { importing = true } label: { Label("Import PGN", systemImage: "plus") }
          .accessibilityIdentifier("importPGN")
      }
    }
    .sheet(isPresented: $importing) {
      NavigationStack {
        ImportPGNView { g in
          importing = false
          opened = g
        }
      }
    }
    .navigationDestination(item: $opened) { g in ReviewLoader(gameID: g.id) }
  }

  private func row(_ g: GameRecord) -> some View {
    HStack(spacing: Theme.Space.s) {
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: Theme.Space.xs) {
          Text(g.outcome.rawValue)
            .font(Theme.Font.headline)
            .foregroundStyle(g.outcome == .win ? Theme.win : g.outcome == .loss ? Theme.loss : Theme.inkSoft)
          Text(g.you == nil ? "\(g.white) vs \(g.black)" : "vs \(g.opponentName)")
            .font(Theme.Font.headline)
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
        }
        Text(verbatim: "\(friendlyDate(g.date)), \((g.moves.count + 1) / 2) moves")
          .font(Theme.Font.callout)
          .foregroundStyle(Theme.inkSoft)
          .lineLimit(1)
      }
      Spacer(minLength: Theme.Space.xs)
      VStack(alignment: .trailing, spacing: 2) {
        if let acc = g.review?.accuracy(g.you ?? .white) {
          Text(String(format: "%.1f", acc))
            .font(.system(.headline, design: .rounded).monospacedDigit())
            .foregroundStyle(Theme.ink)
        }
        if let before = g.ratingBefore, let after = g.ratingAfter, after != before {
          Text(verbatim: after > before ? "+\(after - before)" : "\(after - before)")
            .font(.system(.footnote, design: .rounded).weight(.semibold).monospacedDigit())
            .foregroundStyle(after > before ? Theme.win : Theme.loss)
        }
      }
    }
    .padding(.vertical, 4)
  }
}

struct ImportPGNView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.dismiss) private var dismiss
  var onImported: (GameRecord) -> Void
  @State private var text = ""
  @State private var side = "white"
  @State private var error: String?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        ZStack(alignment: .topLeading) {
          TextEditor(text: $text)
            .font(.system(.footnote, design: .monospaced))
            .scrollContentBackground(.hidden)
            .frame(minHeight: 220)
            .accessibilityIdentifier("pgnField")
          if text.isEmpty {
            Text("Paste a PGN from chess.com, lichess or anywhere")
              .font(Theme.Font.callout)
              .foregroundStyle(Theme.inkFaint)
              .padding(.top, 8)
              .padding(.leading, 5)
              .allowsHitTesting(false)
          }
        }
        .padding(Theme.Space.s)
        .background(Theme.surfaceSunk, in: .rect(cornerRadius: Theme.Radius.button, style: .continuous))
        if let error {
          Text(error).font(Theme.Font.caption).foregroundStyle(Theme.loss)
        }
        Button {
          if let s = UIPasteboard.general.string { text = s }
        } label: { Label("Paste", systemImage: "doc.on.clipboard") }
          .buttonStyle(.secondary)
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
          Text("You were").captionStyle()
          SegmentedControl(options: [("White", "white"), ("Black", "black"), ("Neither", "none")], selection: $side)
        }
        PrimaryButton("Review this game", systemImage: "chart.xyaxis.line") { submit() }
          .accessibilityIdentifier("reviewPGN")
      }
      .padding(.top, Theme.Space.s)
      .screen()
    }
    .background(Theme.ground.ignoresSafeArea())
    .navigationTitle("Import PGN")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
  }

  private func submit() {
    do {
      let p = try PGN.parse(text)
      let you: Side? = side == "white" ? .white : side == "black" ? .black : nil
      let g = GameRecord(
        source: .pgn, white: p.white, black: p.black, result: p.result, moves: p.moves, startFEN: p.startFEN, you: you)
      app.save(g)
      onImported(g)
    } catch {
      self.error = error.localizedDescription
      Haptics.wrong()
    }
  }
}

struct AboutView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.dismiss) private var dismiss
  @State private var confirmReset = false

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: 4) {
          Text(AppInfo.name)
            .font(.system(size: 40, weight: .heavy, design: .rounded))
            .kerning(-1)
            .foregroundStyle(Theme.accent)
            .accessibilityAddTraits(.isHeader)
          Text("Version \(AppInfo.version)").captionStyle()
        }
        Text("Free. No ads, no accounts, no in-app purchases. Works offline.")
        Text("Nothing leaves your phone. Your games, ratings and puzzles are stored only on this device.")
      }
      Section("Credits") {
        credit("Stockfish 17", "Chess engine, GPLv3. The Stockfish developers.", "https://stockfishchess.org")
        credit("Lichess puzzle database", "Puzzles, CC0. lichess.org and its players.", "https://database.lichess.org")
        credit("cburnett pieces", "Piece set by Colin M.L. Burnett, GPLv2+.", "https://github.com/lichess-org/lila")
        credit("ChessKit", "Chess rules for Swift, MIT. chesskit-app.", "https://github.com/chesskit-app/chesskit-swift")
        credit("Accuracy and win %", "Formulas from lichess, AGPL-licensed lila.", "https://lichess.org/page/accuracy")
      }
      Section("Source code") {
        Text("\(AppInfo.name) is free software under the GNU GPL v3, because it ships Stockfish. The full source code is on GitHub.")
          .font(Theme.Font.callout)
        Link("github.com/dinilb/endgame", destination: URL(string: "https://github.com/dinilb/endgame")!)
      }
      Section {
        Button("Erase all my data", role: .destructive) { confirmReset = true }
      }
    }
    .navigationTitle("About")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    .confirmationDialog("Erase all games, ratings and puzzles progress?", isPresented: $confirmReset, titleVisibility: .visible) {
      Button("Erase everything", role: .destructive) { app.resetAll() }
    }
  }

  private func credit(_ title: String, _ detail: String, _ url: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title).font(Theme.Font.headline)
      Text(detail).font(Theme.Font.callout).foregroundStyle(Theme.inkSoft)
      Text(url).font(Theme.Font.caption).foregroundStyle(Theme.accent).textSelection(.enabled)
    }
  }
}

/// "Today, 10:26 pm", "Yesterday, 9:05 am", "Tue 2 Dec", "2 Dec 2025".
func friendlyDate(_ d: Date) -> String {
  let cal = Calendar.current
  let time = d.formatted(date: .omitted, time: .shortened)
  if cal.isDateInToday(d) { return "Today, \(time)" }
  if cal.isDateInYesterday(d) { return "Yesterday, \(time)" }
  if cal.isDate(d, equalTo: .now, toGranularity: .year) { return d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) }
  return d.formatted(.dateTime.day().month(.abbreviated).year())
}
