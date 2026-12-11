// Saved games, ratings and your own blunder puzzles. JSON files on the device only.
import Foundation

public struct GameRecord: Codable, Hashable, Sendable, Identifiable {
  public enum Source: String, Codable, Sendable { case bot, pgn }

  public var id: String
  public var date: Date
  public var source: Source
  public var white: String
  public var black: String
  public var result: String  // "1-0", "0-1", "1/2-1/2", "*"
  public var endReason: String?
  public var moves: [String]  // uci
  public var startFEN: String
  public var you: Side?
  public var botElo: Int?
  public var ratingBefore: Int?
  public var ratingAfter: Int?
  public var review: GameReview?

  public init(
    id: String = UUID().uuidString, date: Date = .now, source: Source, white: String, black: String,
    result: String = "*", endReason: String? = nil, moves: [String] = [], startFEN: String = Rules.startFEN,
    you: Side? = nil, botElo: Int? = nil
  ) {
    self.id = id
    self.date = date
    self.source = source
    self.white = white
    self.black = black
    self.result = result
    self.endReason = endReason
    self.moves = moves
    self.startFEN = startFEN
    self.you = you
    self.botElo = botElo
  }

  public var opponentName: String {
    guard let you else { return "\(white) vs \(black)" }
    return you == .white ? black : white
  }

  /// "Won", "Lost", "Draw" from your side, or the raw result.
  public var outcome: Outcome {
    switch (result, you) {
    case ("1/2-1/2", _): .draw
    case ("1-0", .white?), ("0-1", .black?): .win
    case ("1-0", .black?), ("0-1", .white?): .loss
    default: .unknown
    }
  }

  public enum Outcome: String, Sendable {
    case win = "Won", loss = "Lost", draw = "Draw", unknown = "Game"
    public var score: Double? {
      switch self {
      case .win: 1
      case .loss: 0
      case .draw: 0.5
      case .unknown: nil
      }
    }
  }
}

public struct RatingPoint: Codable, Hashable, Sendable {
  public var date: Date
  public var rating: Int
  public init(date: Date, rating: Int) {
    self.date = date
    self.rating = rating
  }
}

public struct Profile: Codable, Hashable, Sendable {
  public var rating = 800
  public var ratedGames = 0
  public var ratingHistory: [RatingPoint] = []
  public var puzzleRating = 1000
  public var puzzlesPlayed = 0
  public var puzzlesSolved = 0
  public var puzzleHistory: [RatingPoint] = []
  public var lastBotElo = 800
  public var lastColor = "white"
  public var puzzleTheme = "mix"
  /// lichess puzzle ids already seen, newest last (capped)
  public var seenPuzzles: [String] = []
  public init() {}
}

/// A position from your own game where you went wrong.
public struct BlunderPuzzle: Codable, Hashable, Sendable, Identifiable {
  public var id: String
  public var gameId: String
  public var ply: Int
  public var fen: String
  public var bestUci: String
  public var playedSan: String
  public var cls: MoveClass
  public var opponent: String
  public var date: Date
  public var solved: Bool = false
  public var attempts: Int = 0

  public init(
    id: String, gameId: String, ply: Int, fen: String, bestUci: String, playedSan: String, cls: MoveClass,
    opponent: String, date: Date
  ) {
    self.id = id
    self.gameId = gameId
    self.ply = ply
    self.fen = fen
    self.bestUci = bestUci
    self.playedSan = playedSan
    self.cls = cls
    self.opponent = opponent
    self.date = date
  }

  public var moveLabel: String {
    let n = ply / 2 + 1
    return fen.contains(" w ") ? "\(n). \(playedSan)" : "\(n)... \(playedSan)"
  }
}

public final class Library: @unchecked Sendable {
  public let dir: URL
  private let lock = NSLock()

  public init(dir: URL) {
    self.dir = dir
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  }

  public static func appDefault() -> Library {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    return Library(dir: base.appendingPathComponent("ChessCoach", isDirectory: true))
  }

  private func read<T: Decodable>(_ name: String, as: T.Type) -> T? {
    lock.lock()
    defer { lock.unlock() }
    guard let data = try? Data(contentsOf: dir.appendingPathComponent(name)) else { return nil }
    let dec = JSONDecoder()
    dec.dateDecodingStrategy = .secondsSince1970
    return try? dec.decode(T.self, from: data)
  }

  private func write<T: Encodable>(_ name: String, _ value: T) {
    lock.lock()
    defer { lock.unlock() }
    let enc = JSONEncoder()
    enc.dateEncodingStrategy = .secondsSince1970
    guard let data = try? enc.encode(value) else { return }
    try? data.write(to: dir.appendingPathComponent(name), options: .atomic)
  }

  public func loadGames() -> [GameRecord] { read("games.json", as: [GameRecord].self) ?? [] }
  public func saveGames(_ g: [GameRecord]) { write("games.json", Array(g.prefix(300))) }
  public func loadProfile() -> Profile { read("profile.json", as: Profile.self) ?? Profile() }
  public func saveProfile(_ p: Profile) { write("profile.json", p) }
  public func loadBlunders() -> [BlunderPuzzle] { read("blunders.json", as: [BlunderPuzzle].self) ?? [] }
  public func saveBlunders(_ b: [BlunderPuzzle]) { write("blunders.json", b) }
  public func loadCurrent() -> GameRecord? { read("current.json", as: GameRecord.self) }
  public func saveCurrent(_ g: GameRecord?) {
    if let g { write("current.json", g) } else { try? FileManager.default.removeItem(at: dir.appendingPathComponent("current.json")) }
  }

  public func wipe() {
    for f in ["games.json", "profile.json", "blunders.json", "current.json"] {
      try? FileManager.default.removeItem(at: dir.appendingPathComponent(f))
    }
  }
}

public enum Blunders {
  /// Your mistakes, blunders and missed wins in a reviewed game, as puzzles.
  public static func from(_ g: GameRecord) -> [BlunderPuzzle] {
    guard let review = g.review, let you = g.you else { return [] }
    return review.plies.compactMap { p in
      guard p.side == you, let best = p.bestUci, [.mistake, .blunder, .missedWin].contains(p.cls) else { return nil }
      return BlunderPuzzle(
        id: "\(g.id)-\(p.ply)", gameId: g.id, ply: p.ply, fen: p.fenBefore, bestUci: best, playedSan: p.san,
        cls: p.cls, opponent: g.opponentName, date: g.date)
    }
  }

  /// Merge new puzzles in, keeping solved state for ones we already have.
  public static func merge(_ existing: [BlunderPuzzle], _ fresh: [BlunderPuzzle]) -> [BlunderPuzzle] {
    let have = Set(existing.map(\.id))
    return fresh.filter { !have.contains($0.id) } + existing
  }
}
