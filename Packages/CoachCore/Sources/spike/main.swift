// Engine speed check on the Mac: reviews a fixed 80-ply game and prints the time.
// Usage: swift run -c release spike <path to nn-37f18f62d772.nnue> [movetime ms]
import CoachCore
import Foundation

let pgn = """
1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 6. Re1 b5 7. Bb3 d6 8. c3 O-O 9. h3 Nb8 10. d4 Nbd7 \
11. c4 c6 12. cxb5 axb5 13. Nc3 Bb7 14. Bg5 b4 15. Nb1 h6 16. Bh4 c5 17. dxe5 Nxe4 18. Bxe7 Qxe7 19. exd6 Qf6 \
20. Nbd2 Nxd6 21. Nc4 Nxc4 22. Bxc4 Nb6 23. Ne5 Rae8 24. Bxf7+ Rxf7 25. Nxf7 Rxe1+ 26. Qxe1 Kxf7 27. Qe3 Qg5 \
28. Qxg5 hxg5 29. b3 Ke6 30. a3 Kd6 31. axb4 cxb4 32. Ra5 Nd5 33. f3 Bc8 34. Kf2 Bf5 35. Ra7 g6 36. Ra6+ Kc5 \
37. Ke1 Nf4 38. g3 Nxh3 39. Kd2 Kb5 40. Rd6 Kc5
"""

let args = CommandLine.arguments
StockfishEngine.netPath = args.count > 1 ? args[1] : "App/Resources/nn-37f18f62d772.nnue"
let movetime = args.count > 2 ? Int(args[2]) ?? 250 : 250
let parsed = try PGN.parse(pgn)
print("plies: \(parsed.moves.count), movetime \(movetime) ms")
let t0 = Date()
let r = try await Reviewer.review(moves: parsed.moves, movetime: movetime)
let secs = Date().timeIntervalSince(t0)
print(String(format: "SPIKE OK: %d plies reviewed in %.1fs; accuracy W %.1f B %.1f", parsed.moves.count, secs, r.accuracyWhite ?? -1, r.accuracyBlack ?? -1))
for side in [Side.white, .black] {
  let counts = MoveClass.allCases.map { "\($0.rawValue)=\(r.count($0, side: side))" }.joined(separator: " ")
  print("\(side.name): \(counts)")
}
for p in r.plies where p.cls.isError { print("  \(p.ply / 2 + 1)\(p.side == .white ? "." : "...") \(p.san) [\(p.cls.label)] \(p.coach)") }
let t1 = Date()
let bm = try await Bot.move(fen: Rules.startFEN, elo: 600)
let bm2 = try await Bot.move(fen: Rules.startFEN, elo: 2000)
print(String(format: "bot 600 -> %@, bot 2000 -> %@ (%.2fs)", bm ?? "nil", bm2 ?? "nil", Date().timeIntervalSince(t1)))

// Bot ladder check: weaker vs stronger bot, a few games each.
if args.contains("--bots") {
  func play(_ w: Int, _ b: Int) async throws -> String {
    var r = Rules()!
    var n = 0
    while !r.status.isOver && n < 160 {
      let elo = r.sideToMove == .white ? w : b
      guard let m = try await Bot.move(fen: r.fen, elo: elo), r.play(m) != nil else { break }
      n += 1
    }
    switch r.status {
    case .checkmate(let s): return s == .white ? "1-0" : "0-1"
    case .draw: return "1/2"
    case .ongoing: return "unfinished(\(n))"
    }
  }
  for (a, b) in [(400, 1000), (1000, 400), (800, 1500), (1500, 800), (1250, 1500), (1500, 1250), (1250, 1500), (1500, 1250)] {
    let t = Date()
    let res = try await play(a, b)
    print(String(format: "white %d vs black %d: %@ (%.0fs)", a, b, res, Date().timeIntervalSince(t)))
  }
}
