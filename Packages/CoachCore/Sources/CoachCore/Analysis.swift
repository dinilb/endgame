// Pure maths for game review. Formulas follow lichess
// (lila: modules/analyse WinPercent.scala and AccuracyPercent.scala).
import Foundation

/// An engine score from White's point of view.
public struct Score: Codable, Hashable, Sendable {
  public var cp: Int?
  public var mate: Int?
  public init(cp: Int? = nil, mate: Int? = nil) {
    self.cp = cp
    self.mate = mate
  }
  public static func cp(_ v: Int) -> Score { Score(cp: v) }
  public static func mate(_ v: Int) -> Score { Score(mate: v) }

  /// Short label like "+1.3", "-0.4", "M3", "-M2".
  public var label: String {
    if let m = mate { return m >= 0 ? "M\(abs(m))" : "-M\(abs(m))" }
    let v = Double(cp ?? 0) / 100
    return v > 0 ? String(format: "+%.1f", v) : String(format: "%.1f", v)
  }
}

public enum MoveClass: String, Codable, CaseIterable, Sendable {
  case best, excellent, good, inaccuracy, mistake, blunder, missedWin

  public var label: String {
    switch self {
    case .best: "Best"
    case .excellent: "Excellent"
    case .good: "Good"
    case .inaccuracy: "Inaccuracy"
    case .mistake: "Mistake"
    case .blunder: "Blunder"
    case .missedWin: "Missed win"
    }
  }

  /// Annotation glyph shown next to the move.
  public var glyph: String {
    switch self {
    case .best: "★"
    case .excellent: "!"
    case .good: ""
    case .inaccuracy: "?!"
    case .mistake: "?"
    case .blunder: "??"
    case .missedWin: "×"
    }
  }

  public var isError: Bool { [.inaccuracy, .mistake, .blunder, .missedWin].contains(self) }
}

public enum Analysis {
  static let mateCp = 1000

  public static func cp(of s: Score) -> Int {
    if let m = s.mate {
      if m == 0 { return 0 }
      return m > 0 ? mateCp : -mateCp
    }
    return max(-mateCp, min(mateCp, s.cp ?? 0))
  }

  /// White's win % for a score: 50 + 50 * (2 / (1 + exp(-0.00368208 * cp)) - 1), cp clamped to ±1000.
  public static func winPercent(_ s: Score) -> Double {
    let c = Double(cp(of: s))
    return 50 + 50 * (2 / (1 + exp(-0.00368208 * c)) - 1)
  }

  /// lichess move accuracy from the mover's win % before and after the move.
  public static func moveAccuracy(winBefore: Double, winAfter: Double) -> Double {
    if winAfter >= winBefore { return 100 }
    let diff = winBefore - winAfter
    let raw = 103.1668100711649 * exp(-0.04354415386753951 * diff) - 3.166924740191411
    return max(0, min(100, raw + 1))  // +1 uncertainty bonus, as lichess does
  }

  /// Classify one move from the mover's win % before (best play) and after.
  public static func classify(winBefore: Double, winAfter: Double, isBest: Bool, mateBefore: Int? = nil) -> MoveClass {
    let drop = max(0, winBefore - winAfter)
    if isBest || drop < 0.5 { return .best }
    let wasWinning = winBefore >= 75 || (mateBefore ?? 0) > 0
    if wasWinning && drop >= 10 && winAfter < 62 { return .missedWin }
    if drop >= 15 { return .blunder }
    if drop >= 10 { return .mistake }
    if drop >= 5 { return .inaccuracy }
    if drop < 2 { return .excellent }
    return .good
  }

  /// lichess game accuracy per side.
  /// - parameter whiteWins: White's win % for every position, start first (count = plies + 1).
  /// - parameter whiteMovesFirst: false when the game starts with Black to move.
  public static func gameAccuracy(whiteWins: [Double], whiteMovesFirst: Bool = true) -> (white: Double?, black: Double?) {
    let plies = whiteWins.count - 1
    guard plies >= 1 else { return (nil, nil) }
    let windowSize = max(2, min(8, plies / 10))
    let pad = max(0, min(windowSize, whiteWins.count) - 2)
    let padded = Array(repeating: whiteWins[0], count: pad) + whiteWins
    var weights: [Double] = []
    var i = 0
    while i + windowSize <= padded.count {
      weights.append(max(0.5, min(12, stdDev(Array(padded[i..<i + windowSize])))))
      i += 1
    }
    var white: [(Double, Double)] = []
    var black: [(Double, Double)] = []
    for p in 0..<plies {
      let whiteMoved = (p % 2 == 0) == whiteMovesFirst
      let before = whiteMoved ? whiteWins[p] : 100 - whiteWins[p]
      let after = whiteMoved ? whiteWins[p + 1] : 100 - whiteWins[p + 1]
      let acc = moveAccuracy(winBefore: before, winAfter: after)
      let w = p < weights.count ? weights[p] : 1
      if whiteMoved { white.append((acc, w)) } else { black.append((acc, w)) }
    }
    func side(_ xs: [(Double, Double)]) -> Double? {
      guard !xs.isEmpty else { return nil }
      let wSum = xs.reduce(0) { $0 + $1.1 }
      let weighted = xs.reduce(0) { $0 + $1.0 * $1.1 } / wSum
      let harmonic = Double(xs.count) / xs.reduce(0) { $0 + 1 / max($1.0, 0.001) }
      return (weighted + harmonic) / 2
    }
    return (side(white), side(black))
  }

  static func stdDev(_ xs: [Double]) -> Double {
    let m = xs.reduce(0, +) / Double(xs.count)
    return sqrt(xs.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(xs.count))
  }
}

public enum Elo {
  public static func expected(_ rating: Double, vs opp: Double) -> Double {
    1 / (1 + pow(10, (opp - rating) / 400))
  }

  /// New rating after a game. `score` is 1 win, 0.5 draw, 0 loss.
  public static func update(rating: Int, opponent: Int, score: Double, gamesPlayed: Int) -> Int {
    let k: Double = gamesPlayed < 10 ? 48 : gamesPlayed < 30 ? 32 : 20
    return Int((Double(rating) + k * (score - expected(Double(rating), vs: Double(opponent)))).rounded())
  }

  /// Puzzle rating: like lichess, a fast-moving rating that settles after ~20 puzzles.
  public static func updatePuzzle(rating: Int, puzzle: Int, solved: Bool, attempts: Int) -> Int {
    let k: Double = attempts < 20 ? 40 : 20
    return Int((Double(rating) + k * ((solved ? 1 : 0) - expected(Double(rating), vs: Double(puzzle)))).rounded())
  }
}
