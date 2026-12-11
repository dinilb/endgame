// Offline puzzles from the lichess puzzle database (CC0), bundled as SQLite.
import Foundation
import SQLite3

public struct Puzzle: Hashable, Sendable, Identifiable {
  public var id: String
  /// Position before the opponent's setup move (lichess format).
  public var fen: String
  /// moves[0] is the opponent's move; you play moves[1], moves[3], ...
  public var moves: [String]
  public var rating: Int
  public var themes: [String]

  /// Side you play.
  public var you: Side { fen.contains(" w ") ? .black : .white }
}

public struct PuzzleTheme: Hashable, Sendable, Identifiable {
  public var id: String
  public var name: String
  public static let all: [PuzzleTheme] = [
    .init(id: "mix", name: "Mixed"),
    .init(id: "mateIn1", name: "Mate in 1"),
    .init(id: "mateIn2", name: "Mate in 2"),
    .init(id: "mateIn3", name: "Mate in 3"),
    .init(id: "fork", name: "Forks"),
    .init(id: "pin", name: "Pins"),
    .init(id: "skewer", name: "Skewers"),
    .init(id: "hangingPiece", name: "Hanging pieces"),
    .init(id: "discoveredAttack", name: "Discovered attacks"),
    .init(id: "sacrifice", name: "Sacrifices"),
    .init(id: "backRankMate", name: "Back rank"),
    .init(id: "endgame", name: "Endgames"),
    .init(id: "opening", name: "Openings"),
    .init(id: "promotion", name: "Promotion"),
    .init(id: "defensiveMove", name: "Defence"),
  ]
}

public final class PuzzleDB: @unchecked Sendable {
  private var db: OpaquePointer?
  private let lock = NSLock()

  public init?(path: String) {
    guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK else { return nil }
  }

  deinit { sqlite3_close(db) }

  public var count: Int {
    lock.lock()
    defer { lock.unlock() }
    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM puzzles", -1, &stmt, nil) == SQLITE_OK else { return 0 }
    defer { sqlite3_finalize(stmt) }
    return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int(stmt, 0)) : 0
  }

  /// A random puzzle near `rating` for `theme`, skipping ids in `exclude`. Widens the window until it finds one.
  public func next(rating: Int, theme: String = "mix", exclude: Set<String> = []) -> Puzzle? {
    lock.lock()
    defer { lock.unlock() }
    for window in [75, 150, 300, 600, 3000] {
      let sql =
        "SELECT id, fen, moves, rating, themes FROM puzzles WHERE rating BETWEEN ? AND ?"
        + (theme == "mix" ? "" : " AND themes LIKE ?") + " ORDER BY RANDOM() LIMIT 12"
      var stmt: OpaquePointer?
      guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
      sqlite3_bind_int(stmt, 1, Int32(rating - window))
      sqlite3_bind_int(stmt, 2, Int32(rating + window))
      if theme != "mix" {
        sqlite3_bind_text(stmt, 3, "% \(theme) %", -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
      }
      var found: Puzzle?
      while sqlite3_step(stmt) == SQLITE_ROW {
        let p = Puzzle(
          id: String(cString: sqlite3_column_text(stmt, 0)),
          fen: String(cString: sqlite3_column_text(stmt, 1)),
          moves: String(cString: sqlite3_column_text(stmt, 2)).split(separator: " ").map(String.init),
          rating: Int(sqlite3_column_int(stmt, 3)),
          themes: String(cString: sqlite3_column_text(stmt, 4)).split(separator: " ").map(String.init))
        if !exclude.contains(p.id) {
          found = p
          break
        }
      }
      sqlite3_finalize(stmt)
      if let found { return found }
    }
    return nil
  }
}

/// Step-by-step puzzle play. Pure logic; the view feeds it moves.
public struct PuzzleRun: Sendable {
  public enum Feedback: Equatable, Sendable { case playing, correct, wrong, solved }

  public let puzzle: Puzzle
  public private(set) var rules: Rules
  /// index into puzzle.moves of the next expected move
  public private(set) var step = 0
  public private(set) var feedback: Feedback = .playing
  public private(set) var lastMove: PlayedMove?
  public private(set) var mistakes = 0

  public init?(_ p: Puzzle) {
    guard let r = Rules(fen: p.fen), !p.moves.isEmpty else { return nil }
    puzzle = p
    rules = r
  }

  /// Play the opponent's setup move (call once, after a short pause).
  public mutating func start() {
    guard step == 0 else { return }
    lastMove = rules.play(puzzle.moves[0])
    step = 1
  }

  /// Your move. Returns the opponent's reply to animate next, if any.
  @discardableResult
  public mutating func attempt(_ uci: String) -> String? {
    guard feedback == .playing || feedback == .correct, step < puzzle.moves.count else { return nil }
    let expected = puzzle.moves[step]
    var trial = rules
    guard let played = trial.play(uci) else { return nil }
    // lichess accepts any mate on the last move
    let isLast = step == puzzle.moves.count - 1
    guard uci == expected || (isLast && played.isMate) else {
      feedback = .wrong
      mistakes += 1
      return nil
    }
    rules = trial
    lastMove = played
    step += 1
    if step >= puzzle.moves.count {
      feedback = .solved
      return nil
    }
    feedback = .correct
    return puzzle.moves[step]
  }

  /// The opponent's reply after a correct move.
  public mutating func playReply() {
    guard feedback == .correct, step < puzzle.moves.count else { return }
    lastMove = rules.play(puzzle.moves[step])
    step += 1
    if step >= puzzle.moves.count { feedback = .solved }
  }

  /// Try again after a wrong move (the position hasn't changed).
  public mutating func retry() {
    if feedback == .wrong { feedback = .playing }
  }

  /// The move you should play now.
  public var solutionMove: String? { step < puzzle.moves.count ? puzzle.moves[step] : nil }
}
