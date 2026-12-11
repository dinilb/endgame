// Runs the engine over a saved game (with progress), then shows ReviewScreen.
import CoachCore
import SwiftUI

struct ReviewLoader: View {
  @Environment(AppModel.self) private var app
  let gameID: String
  @State private var retry: BlunderPuzzle?

  private var game: GameRecord? { app.games.first { $0.id == gameID } }

  var body: some View {
    Group {
      if let g = game, let review = g.review {
        ReviewScreen(review: review, you: g.you ?? .white, opponentName: g.you == nil ? "Black" : g.opponentName, onRetry: { ply in
          retry = Blunders.from(g).first { $0.ply == ply.ply }
            ?? BlunderPuzzle(
              id: "\(g.id)-\(ply.ply)", gameId: g.id, ply: ply.ply, fen: ply.fenBefore, bestUci: ply.bestUci ?? "",
              playedSan: ply.san, cls: ply.cls, opponent: g.opponentName, date: g.date)
        }, startAtFirstMistake: true)
        .accessibilityIdentifier("reviewScreen")
      } else if let error = app.reviewErrors[gameID] {
        ContentUnavailableView("Couldn't review this game", systemImage: "exclamationmark.triangle", description: Text(error))
      } else {
        let (done, total) = app.reviewProgress[gameID] ?? (0, (game?.moves.count ?? 0) + 1)
        VStack(spacing: Theme.Space.m) {
          ProgressView(value: Double(done), total: Double(max(total, 1)))
            .tint(Theme.accent)
          Text("Reviewing move \(min(done / 2 + 1, total / 2 + 1)) of \(total / 2 + 1)")
            .font(Theme.Font.callout)
            .foregroundStyle(Theme.inkSoft)
            .monospacedDigit()
        }
        .padding(Theme.Space.xxl)
        .frame(maxHeight: .infinity)
        .screen()
        .navigationTitle("Review")
        .navigationBarTitleDisplayMode(.inline)
      }
    }
    .onAppear { app.startReview(gameID) }
    .sheet(item: $retry) { b in
      NavigationStack { BlunderSolveView(puzzle: b) }
    }
  }
}
