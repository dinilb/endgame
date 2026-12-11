import Foundation
import Testing

@testable import CoachCore

@Suite struct AnalysisTests {
  @Test func winPercentMatchesLichess() {
    #expect(abs(Analysis.winPercent(.cp(0)) - 50) < 1e-9)
    // lichess: +100cp ≈ 59.1%, +300cp ≈ 75.1%
    #expect(abs(Analysis.winPercent(.cp(100)) - 59.1) < 0.1)
    #expect(abs(Analysis.winPercent(.cp(300)) - 75.1) < 0.2)
    #expect(Analysis.winPercent(.cp(5000)) == Analysis.winPercent(.cp(1000)))
    #expect(Analysis.winPercent(.mate(3)) > 97)
    #expect(Analysis.winPercent(.mate(-2)) < 3)
  }

  @Test func moveAccuracy() {
    #expect(Analysis.moveAccuracy(winBefore: 50, winAfter: 55) == 100)
    #expect(Analysis.moveAccuracy(winBefore: 50, winAfter: 50) == 100)
    let small = Analysis.moveAccuracy(winBefore: 60, winAfter: 55)
    let big = Analysis.moveAccuracy(winBefore: 60, winAfter: 20)
    #expect(small > 80 && small < 100)
    #expect(big < 25)
    #expect(Analysis.moveAccuracy(winBefore: 100, winAfter: 0) >= 0)
  }

  @Test func classifyThresholds() {
    #expect(Analysis.classify(winBefore: 50, winAfter: 40, isBest: true) == .best)
    #expect(Analysis.classify(winBefore: 50, winAfter: 49.8, isBest: false) == .best)
    #expect(Analysis.classify(winBefore: 50, winAfter: 49, isBest: false) == .excellent)
    #expect(Analysis.classify(winBefore: 50, winAfter: 47, isBest: false) == .good)
    #expect(Analysis.classify(winBefore: 50, winAfter: 44, isBest: false) == .inaccuracy)
    #expect(Analysis.classify(winBefore: 50, winAfter: 38, isBest: false) == .mistake)
    #expect(Analysis.classify(winBefore: 50, winAfter: 20, isBest: false) == .blunder)
    #expect(Analysis.classify(winBefore: 90, winAfter: 50, isBest: false) == .missedWin)
    #expect(Analysis.classify(winBefore: 60, winAfter: 50, isBest: false, mateBefore: 2) == .missedWin)
    // still winning after a big drop: not a missed win
    #expect(Analysis.classify(winBefore: 99, winAfter: 85, isBest: false) == .mistake)
  }

  @Test func gameAccuracyPerfectAndBad() {
    let flat = Array(repeating: 50.0, count: 41)
    let a = Analysis.gameAccuracy(whiteWins: flat)
    #expect(a.white! > 99.9 && a.black! > 99.9)
    // White throws the game away on ply 10
    var w = Array(repeating: 55.0, count: 41)
    for i in 11...40 { w[i] = 10 }
    let b = Analysis.gameAccuracy(whiteWins: w)
    #expect(b.white! < b.black!)
    #expect(Analysis.gameAccuracy(whiteWins: [50]).white == nil)
  }

  @Test func elo() {
    #expect(Elo.update(rating: 800, opponent: 800, score: 1, gamesPlayed: 0) == 824)
    #expect(Elo.update(rating: 800, opponent: 800, score: 0, gamesPlayed: 50) == 790)
    #expect(Elo.update(rating: 1200, opponent: 400, score: 1, gamesPlayed: 50) == 1200)
    #expect(Elo.updatePuzzle(rating: 1000, puzzle: 1000, solved: true, attempts: 0) == 1020)
  }
}

@Suite struct RulesTests {
  @Test func playAndSAN() throws {
    var r = try #require(Rules())
    #expect(r.legalMoves().count == 20)
    #expect(r.play("e2e4")?.san == "e4")
    #expect(r.sideToMove == .black)
    #expect(r.play("e2e4") == nil)
    #expect(r.uci(fromSAN: "Nf6") == "g8f6")
  }

  @Test func scholarsMate() throws {
    var r = try #require(Rules())
    for m in ["e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6"] { #expect(r.play(m) != nil) }
    let mateMove = r.play("h5f7")
    let mate = try #require(mateMove)
    #expect(mate.san == "Qxf7#")
    #expect(mate.isMate && mate.captured == .pawn)
    #expect(r.status == .checkmate(winner: .white))
    #expect(r.legalMoves().isEmpty)
  }

  @Test func promotionAndCastling() throws {
    var r = try #require(Rules(fen: "8/P6k/8/8/8/8/8/4K2R w K - 0 1"))
    #expect(r.legalMoves().contains("a7a8n"))
    let c = try #require(r.peek("e1g1"))
    #expect(c.san == "O-O")
    let promo = r.play("a7a8n")
    let p = try #require(promo)
    #expect(p.san.hasPrefix("a8=N"))
    #expect(p.uci == "a7a8n")
  }

  @Test func stalemate() throws {
    let r = try #require(Rules(fen: "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"))
    #expect(r.status == .draw(reason: "stalemate"))
  }
}

@Suite struct PGNTests {
  @Test func parsesChessComStylePGN() throws {
    let pgn = """
      [Event "Live Chess"]
      [Site "Chess.com"]
      [White "alice"]
      [Black "bob"]
      [Result "1-0"]

      1. e4 {[%clk 0:09:58]} 1... e5 2. Nf3 Nc6 (2... d6 3. d4) 3. Bc4 $1 Nf6?? 4. Ng5 d5 5. exd5 Na5 6. Bb5+ c6 7. dxc6 bxc6 8. Qf3 1-0
      """
    let p = try PGN.parse(pgn)
    #expect(p.white == "alice" && p.result == "1-0")
    #expect(p.moves.count == 15)
    #expect(p.moves.first == "e2e4" && p.moves.last == "d1f3")
  }

  @Test func resultFromFinalPosition() throws {
    let p = try PGN.parse("1. e4 e5 2. Nf3 d6 3. Bc4 Bg4 4. Nc3 g6 5. Nxe5 Bxd1 6. Bxf7+ Ke7 7. Nd5#")
    #expect(p.result == "1-0")
    #expect(try PGN.parse("1. e4 e5 0-1").result == "0-1")
  }

  @Test func rejectsIllegal() {
    #expect(throws: PGNError.self) { try PGN.parse("1. e4 e5 2. Ke3") }
    #expect(throws: PGNError.self) { try PGN.parse("hello") }
  }

  @Test func exportRoundTrip() throws {
    let moves = ["e2e4", "e7e5", "g1f3"]
    let text = PGN.export(white: "You", black: "Bot", result: "*", date: .now, moves: moves)
    #expect(text.contains("1. e4 e5 2. Nf3"))
    #expect(try PGN.parse(text).moves == moves)
  }
}

@Suite struct CoachTests {
  func review(_ moves: [String], scores: [Score], bests: [String?]) -> GameReview {
    let (fens, played) = replay(moves)!
    return Reviewer.build(fens: fens, moves: played, scores: scores, bests: bests, movetime: 0)
  }

  @Test func hangingPieceLine() {
    // 1. e4 e5 2. Nf3 Nc6 3. Ng5?? — no: use a clean hang: 1. e4 d5 2. Qg4?? Bxg4
    let r = review(
      ["e2e4", "d7d5", "d1g4"],
      scores: [.cp(30), .cp(40), .cp(30), .cp(-900)],
      bests: ["e2e4", "e4d5", "c8g4", "c8g4"])
    let p = r.plies[2]
    #expect(p.cls == .blunder)
    #expect(p.coach.contains("queen") && p.coach.contains("Bxg4"))
  }

  @Test func allowsMateLine() {
    // 1. f3 e5 2. g4?? Qh4#
    let r = review(
      ["f2f3", "e7e5", "g2g4"],
      scores: [.cp(20), .cp(-60), .cp(-70), .mate(-1)],
      bests: ["e2e4", "e2e4", "e2e4", "d8h4"])
    #expect(r.plies[2].cls == .blunder)
    #expect(r.plies[2].coach.contains("mate in 1"))
    #expect(r.plies[2].coach.contains("Qh4#"))
  }

  @Test func missedMateLine() {
    let r = review(
      ["e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5h4"],
      scores: [.cp(30), .cp(30), .cp(30), .cp(40), .cp(50), .mate(1), .mate(1), .cp(20)],
      bests: ["e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7", "f6e4"])
    let p = r.plies[6]
    #expect(p.cls == .missedWin)
    #expect(p.coach.contains("mate in 1") && p.coach.contains("Qxf7#"))
  }

  @Test func blundersBecomePuzzles() {
    let r = review(
      ["f2f3", "e7e5", "g2g4"],
      scores: [.cp(20), .cp(-60), .cp(-70), .mate(-1)],
      bests: ["e2e4", "e2e4", "e2e4", "d8h4"])
    var g = GameRecord(source: .bot, white: "You", black: "Bot", moves: ["f2f3", "e7e5", "g2g4"], you: .white)
    g.review = r
    let b = Blunders.from(g)
    #expect(b.count == 1 && b[0].bestUci == "e2e4" && b[0].ply == 2)
    #expect(Blunders.merge(b, Blunders.from(g)).count == 1)
  }
}

@Suite struct PuzzleRunTests {
  @Test func solvesLichessFormat() throws {
    // White to move plays Qh5?; black's setup move is a blunder, you (black) ... use a simple mate:
    // fen: black to move; black plays a6, white mates Qxf7#
    let p = Puzzle(
      id: "t", fen: "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 4 4",
      moves: ["a7a6", "h5f7"], rating: 600, themes: ["mateIn1"])
    #expect(p.you == .white)
    var run = try #require(PuzzleRun(p))
    run.start()
    #expect(run.attempt("h5h4") == nil && run.feedback == .wrong)
    run.retry()
    run.attempt("h5f7")
    #expect(run.feedback == .solved)
  }

  @Test func multiMoveWithReply() throws {
    let p = Puzzle(
      id: "t2", fen: "6k1/5ppp/8/8/8/8/5PPP/R5K1 b - - 0 1",
      moves: ["g8f8", "a1a8", "f8e7", "a8a7"], rating: 900, themes: [])
    var run = try #require(PuzzleRun(p))
    run.start()
    #expect(run.attempt("a1a8") == "f8e7")
    #expect(run.feedback == .correct)
    run.playReply()
    run.attempt("a8a7")
    #expect(run.feedback == .solved)
  }
}

@Suite struct LibraryTests {
  @Test func roundTrip() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let lib = Library(dir: dir)
    var p = lib.loadProfile()
    #expect(p.rating == 800)
    p.rating = 950
    lib.saveProfile(p)
    let g = GameRecord(source: .pgn, white: "a", black: "b", result: "0-1", moves: ["e2e4"], you: .white)
    lib.saveGames([g])
    #expect(lib.loadProfile().rating == 950)
    #expect(lib.loadGames().first?.outcome == .loss)
    lib.wipe()
    #expect(lib.loadGames().isEmpty)
  }
}
