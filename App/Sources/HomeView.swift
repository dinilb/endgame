// Home: your rating, one button to play, puzzles and blunders, last game.
import CoachCore
import SwiftUI

struct HomeView: View {
  @Environment(AppModel.self) private var app
  @State private var showAbout = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xl) {
        rating
        PrimaryButton("Play a bot", systemImage: "play.fill") { app.tab = .play }
          .accessibilityIdentifier("playBot")
        HStack(spacing: Theme.Space.s) {
          Button { app.tab = .puzzles } label: {
            tile("Puzzles", value: "\(app.profile.puzzleRating)", note: "\(app.profile.puzzlesSolved) solved")
          }
          NavigationLink { BlundersView() } label: {
            tile("Your blunders", value: "\(app.openBlunders.count)", note: "to fix")
          }
        }
        .buttonStyle(.plain)
        if let last = app.games.first { lastGame(last) }
      }
      .padding(.top, Theme.Space.s)
      .padding(.bottom, Theme.Space.xl)
      .screen()
    }
    .background(Theme.ground.ignoresSafeArea())
    .navigationTitle("Today")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button { showAbout = true } label: { Image(systemName: "gearshape") }
          .accessibilityLabel("About")
      }
    }
    .sheet(isPresented: $showAbout) { NavigationStack { AboutView() } }
  }

  private var rating: some View {
    VStack(alignment: .leading, spacing: Theme.Space.xxs) {
      Text(String(app.profile.rating))
        .font(Theme.Font.hero)
        .tracking(-3)
        .foregroundStyle(Theme.accent)
        .minimumScaleFactor(0.5)
        .lineLimit(1)
        .accessibilityIdentifier("rating")
      Text(ratingNote).captionStyle()
      if app.profile.ratingHistory.count >= 2 {
        RatingLine(points: app.profile.ratingHistory.suffix(30).map(\.rating))
          .frame(height: 36)
          .padding(.top, Theme.Space.xs)
      }
    }
  }

  private var ratingNote: String {
    if app.profile.ratedGames == 0 { return "Play your first game to get a rating." }
    if let d = app.ratingChange30d, d != 0 { return "Your rating, \(d > 0 ? "up" : "down") \(abs(d)) this month" }
    return "Your rating after \(app.profile.ratedGames) rated game\(app.profile.ratedGames == 1 ? "" : "s")"
  }

  private func tile(_ title: String, value: String, note: String) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.xxs) {
      Text(title).captionStyle()
      Text(value).font(.system(.title, design: .rounded).weight(.bold).monospacedDigit()).foregroundStyle(Theme.ink)
      Text(note).font(Theme.Font.callout).foregroundStyle(Theme.inkSoft)
    }
    .card()
  }

  private func lastGame(_ g: GameRecord) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      Text("Last game").captionStyle()
      HStack(alignment: .firstTextBaseline) {
        Text(g.outcome.rawValue)
          .font(Theme.Font.title)
          .foregroundStyle(g.outcome == .win ? Theme.win : g.outcome == .loss ? Theme.loss : Theme.ink)
        Text("vs \(g.opponentName)").font(Theme.Font.callout).foregroundStyle(Theme.inkSoft)
        Spacer()
        if let acc = g.you.flatMap({ g.review?.accuracy($0) }) {
          Text(String(format: "%.1f%%", acc)).font(Theme.Font.headline.monospacedDigit()).foregroundStyle(Theme.ink)
        }
      }
      NavigationLink { ReviewLoader(gameID: g.id) } label: {
        Text(g.review == nil ? "Review" : "Open review").frame(maxWidth: .infinity)
      }
      .buttonStyle(.secondary)
    }
    .card()
  }
}

/// Tiny rating line: accent, 2 pt, no fill.
struct RatingLine: View {
  let points: [Int]
  var body: some View {
    GeometryReader { geo in
      let lo = Double(points.min() ?? 0), hi = Double(max(points.max() ?? 1, (points.min() ?? 0) + 1))
      Path { p in
        for (i, v) in points.enumerated() {
          let x = geo.size.width * CGFloat(i) / CGFloat(max(points.count - 1, 1))
          let y = geo.size.height * (1 - CGFloat((Double(v) - lo) / (hi - lo)))
          i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
        }
      }
      .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }
    .accessibilityHidden(true)
  }
}
