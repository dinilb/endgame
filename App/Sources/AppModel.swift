// App-wide state: profile, saved games, blunder puzzles, the puzzle database.
import CoachCore
import Foundation
import Observation

enum AppInfo {
  static var name: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Endgame" }
  static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0" }
}

@MainActor @Observable
final class AppModel {
  let library: Library
  let puzzles: PuzzleDB?
  var profile: Profile
  var games: [GameRecord]
  var blunders: [BlunderPuzzle]

  /// Reviews running in the background: game id -> (positions done, total).
  var reviewProgress: [String: (done: Int, total: Int)] = [:]
  var reviewErrors: [String: String] = [:]
  private var reviewTasks: [String: Task<Void, Never>] = [:]

  /// Set to jump tabs from anywhere.
  var tab: Tab = .home
  enum Tab: Hashable { case home, play, puzzles, history }

  init(library: Library = .appDefault()) {
    self.library = library
    if ProcessInfo.processInfo.arguments.contains("-resetData") { library.wipe() }
    profile = library.loadProfile()
    games = library.loadGames()
    blunders = library.loadBlunders()
    puzzles = Bundle.main.path(forResource: "puzzles", ofType: "sqlite").flatMap(PuzzleDB.init(path:))
    StockfishEngine.netPath = Bundle.main.path(forResource: "nn-37f18f62d772", ofType: "nnue")
  }

  // MARK: Games

  func save(_ game: GameRecord) {
    if let i = games.firstIndex(where: { $0.id == game.id }) { games[i] = game } else { games.insert(game, at: 0) }
    library.saveGames(games)
  }

  func delete(_ ids: [String]) {
    games.removeAll { ids.contains($0.id) }
    blunders.removeAll { ids.contains($0.gameId) }
    library.saveGames(games)
    library.saveBlunders(blunders)
  }

  /// A bot game ended: update your rating.
  func finishRated(_ game: inout GameRecord) {
    guard game.source == .bot, let elo = game.botElo, let score = game.outcome.score, game.ratingAfter == nil else { return }
    game.ratingBefore = profile.rating
    let new = Elo.update(rating: profile.rating, opponent: elo, score: score, gamesPlayed: profile.ratedGames)
    profile.rating = max(100, new)
    profile.ratedGames += 1
    profile.ratingHistory.append(RatingPoint(date: game.date, rating: profile.rating))
    game.ratingAfter = profile.rating
    library.saveProfile(profile)
  }

  /// Review finished: keep it and turn your mistakes into puzzles.
  func attach(_ review: GameReview, to id: String) {
    guard var g = games.first(where: { $0.id == id }) else { return }
    g.review = review
    save(g)
    blunders = Blunders.merge(blunders, Blunders.from(g))
    library.saveBlunders(blunders)
  }

  /// Start reviewing a game in the background (no-op if it's reviewed or already running).
  func startReview(_ id: String) {
    guard reviewTasks[id] == nil, let g = games.first(where: { $0.id == id }), g.review == nil else { return }
    reviewErrors[id] = nil
    reviewProgress[id] = (0, g.moves.count + 1)
    reviewTasks[id] = Task {
      do {
        let r = try await Reviewer.review(moves: g.moves, from: g.startFEN, movetime: 200) { d, t in
          Task { @MainActor [weak self] in self?.reviewProgress[id] = (d, t) }
        }
        attach(r, to: id)
      } catch {
        reviewErrors[id] = error.localizedDescription
      }
      reviewProgress[id] = nil
      reviewTasks[id] = nil
    }
  }

  func markBlunder(_ id: String, solved: Bool) {
    guard let i = blunders.firstIndex(where: { $0.id == id }) else { return }
    blunders[i].attempts += 1
    if solved { blunders[i].solved = true }
    library.saveBlunders(blunders)
  }

  // MARK: Puzzles

  func recordPuzzle(_ p: Puzzle, solved: Bool) -> Int {
    let before = profile.puzzleRating
    profile.puzzleRating = max(100, Elo.updatePuzzle(rating: before, puzzle: p.rating, solved: solved, attempts: profile.puzzlesPlayed))
    profile.puzzlesPlayed += 1
    if solved { profile.puzzlesSolved += 1 }
    profile.puzzleHistory.append(RatingPoint(date: .now, rating: profile.puzzleRating))
    profile.seenPuzzles.append(p.id)
    if profile.seenPuzzles.count > 3000 { profile.seenPuzzles.removeFirst(500) }
    library.saveProfile(profile)
    return profile.puzzleRating - before
  }

  func saveProfile() { library.saveProfile(profile) }

  func resetAll() {
    library.wipe()
    profile = Profile()
    games = []
    blunders = []
  }

  // MARK: Derived

  var ratingChange30d: Int? {
    let cutoff = Date.now.addingTimeInterval(-30 * 86400)
    guard profile.ratingHistory.contains(where: { $0.date >= cutoff }) else { return nil }
    let start = profile.ratingHistory.last(where: { $0.date < cutoff })?.rating ?? Profile().rating
    return profile.rating - start
  }

  var openBlunders: [BlunderPuzzle] { blunders.filter { !$0.solved } }
}
