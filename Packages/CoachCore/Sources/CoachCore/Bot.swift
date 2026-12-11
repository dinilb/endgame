// Picks the bot's move for a target strength (400-2500).
// From 1320 up, Stockfish's own UCI_Elo does the work. Below that floor we search a few
// candidate lines shallowly at a low Skill Level and pick among them like a weaker human:
// usually a decent move, sometimes a slip, now and then a plain blunder.
import Foundation

public enum Bot {
  public static let minElo = 400
  public static let maxElo = 2500
  static let uciFloor = 1320

  public static func describe(_ elo: Int) -> String {
    switch elo {
    case ..<700: "Just learning"
    case ..<1000: "Casual"
    case ..<1300: "Club beginner"
    case ..<1600: "Club player"
    case ..<1900: "Strong club"
    case ..<2200: "Expert"
    default: "Master"
    }
  }

  static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

  public static func move<R: RandomNumberGenerator>(
    fen: String, elo: Int, engine: StockfishEngine = .shared, rng: inout R
  ) async throws -> String? {
    if elo >= uciFloor {
      let t = Double(elo - uciFloor) / Double(maxElo - uciFloor)
      let r = try await engine.search(SearchRequest(fen: fen, movetime: Int(lerp(250, 900, t)), limitElo: elo))
      return r.bestMove
    }

    let t = max(0, min(1, Double(elo - minElo) / Double(uciFloor - minElo)))
    guard let rules = Rules(fen: fen) else { return nil }
    let legal = rules.legalMoves()
    guard !legal.isEmpty else { return nil }

    // a plain random move now and then at the very bottom
    if Double.random(in: 0..<1, using: &rng) < lerp(0.15, 0.02, t) {
      return legal.randomElement(using: &rng)
    }

    let r = try await engine.search(
      SearchRequest(fen: fen, depth: Int(lerp(1, 5, t).rounded()), multipv: 6, skill: Int(lerp(0, 3, t).rounded())))
    guard !r.lines.isEmpty else { return r.bestMove }

    // sometimes ignore the engine's ranking entirely and grab any candidate
    if Double.random(in: 0..<1, using: &rng) < lerp(0.30, 0.08, t), let any = r.lines.randomElement(using: &rng)?.pv.first {
      return any
    }

    let white = rules.sideToMove == .white
    let cands = r.lines.compactMap { l -> (String, Double)? in
      guard let u = l.pv.first else { return nil }
      let w = Analysis.winPercent(l.score)
      return (u, white ? w : 100 - w)
    }
    let best = cands.map(\.1).max() ?? 50
    // temperature in win % points: large at 400 (barely cares), small near 1300
    let temp = lerp(22, 7, t)
    let weights = cands.map { exp(($0.1 - best) / temp) }
    var x = Double.random(in: 0..<weights.reduce(0, +), using: &rng)
    for (i, w) in weights.enumerated() {
      x -= w
      if x <= 0 { return cands[i].0 }
    }
    return cands.first?.0
  }

  public static func move(fen: String, elo: Int, engine: StockfishEngine = .shared) async throws -> String? {
    var g = SystemRandomNumberGenerator()
    return try await move(fen: fen, elo: elo, engine: engine, rng: &g)
  }

  /// Full-strength best move for the hint button.
  public static func hint(fen: String, engine: StockfishEngine = .shared) async throws -> String? {
    try await engine.search(SearchRequest(fen: fen, movetime: 700)).bestMove
  }
}
