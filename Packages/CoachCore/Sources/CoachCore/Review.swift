// Runs Stockfish over every position of a game and builds the review.
import Foundation

public struct PlyReview: Codable, Hashable, Sendable, Identifiable {
  public var id: Int { ply }
  public var ply: Int
  public var san: String
  public var uci: String
  public var side: Side
  public var fenBefore: String
  public var fenAfter: String
  public var cls: MoveClass
  public var bestUci: String?
  public var bestSan: String?
  public var winBefore: Double  // mover's view
  public var winAfter: Double  // mover's view
  public var coach: String
}

public struct GameReview: Codable, Hashable, Sendable {
  public var plies: [PlyReview]
  public var scores: [Score]  // per position, White's view
  public var whiteWins: [Double]  // per position
  public var accuracyWhite: Double?
  public var accuracyBlack: Double?
  public var movetime: Int

  public func count(_ cls: MoveClass, side: Side) -> Int {
    plies.filter { $0.side == side && $0.cls == cls }.count
  }

  public func accuracy(_ side: Side) -> Double? { side == .white ? accuracyWhite : accuracyBlack }
}

public enum Reviewer {
  /// Score for a finished position, or nil if the game goes on.
  static func terminalScore(_ fen: String) -> Score? {
    guard let r = Rules(fen: fen) else { return nil }
    switch r.status {
    case .checkmate(let winner): return .mate(winner == .white ? 1 : -1)
    case .draw: return .cp(0)
    case .ongoing: return nil
    }
  }

  /// Builds the review from per-position engine results. Pure; used by `review` and tests.
  public static func build(fens: [String], moves: [PlayedMove], scores: [Score], bests: [String?], movetime: Int) -> GameReview {
    let whiteWins = scores.map(Analysis.winPercent)
    var plies: [PlyReview] = []
    for (i, m) in moves.enumerated() {
      let white = m.side == .white
      let before = white ? whiteWins[i] : 100 - whiteWins[i]
      let after = white ? whiteWins[i + 1] : 100 - whiteWins[i + 1]
      let mateBefore = scores[i].mate.map { white ? $0 : -$0 }
      let cls = Analysis.classify(winBefore: before, winAfter: after, isBest: bests[i] == m.uci, mateBefore: mateBefore)
      let bestSan = bests[i].flatMap { Rules(fen: fens[i])?.san(of: $0) }
      let coach = Coach.line(
        CoachInput(
          cls: cls, fenBefore: fens[i], fenAfter: fens[i + 1], played: m, bestUci: bests[i],
          replyUci: bests[i + 1], scoreBefore: scores[i], scoreAfter: scores[i + 1], drop: max(0, before - after)))
      plies.append(
        PlyReview(
          ply: i, san: m.san, uci: m.uci, side: m.side, fenBefore: fens[i], fenAfter: fens[i + 1], cls: cls,
          bestUci: bests[i], bestSan: bestSan, winBefore: before, winAfter: after, coach: coach))
    }
    let whiteFirst = fens.first.map { !$0.contains(" b ") } ?? true
    let acc = Analysis.gameAccuracy(whiteWins: whiteWins, whiteMovesFirst: whiteFirst)
    return GameReview(
      plies: plies, scores: scores, whiteWins: whiteWins, accuracyWhite: acc.white, accuracyBlack: acc.black,
      movetime: movetime)
  }

  /// Analyse a whole game. `progress` gets (done, total) positions.
  public static func review(
    moves uciMoves: [String], from startFEN: String = Rules.startFEN, movetime: Int = 250,
    engine: StockfishEngine = .shared, progress: (@Sendable (Int, Int) -> Void)? = nil
  ) async throws -> GameReview {
    guard let (fens, moves) = replay(uciMoves, from: startFEN) else { throw ReviewError.illegalMove }
    var scores: [Score] = []
    var bests: [String?] = []
    await engine.newGame()
    for (i, fen) in fens.enumerated() {
      try Task.checkCancellation()
      if let t = terminalScore(fen) {
        scores.append(t)
        bests.append(nil)
      } else {
        let r = try await engine.search(SearchRequest(fen: fen, movetime: movetime, depth: 20))
        scores.append(r.score)
        bests.append(r.bestMove)
      }
      progress?(i + 1, fens.count)
    }
    return build(fens: fens, moves: moves, scores: scores, bests: bests, movetime: movetime)
  }
}

public enum ReviewError: Error {
  case illegalMove
}
