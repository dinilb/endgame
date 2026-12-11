// One game against the bot: your moves, the bot's replies, takeback, hint, resign.
import CoachCore
import Foundation
import Observation

@MainActor @Observable
final class PlayModel {
  private(set) var record: GameRecord
  private(set) var rules: Rules
  private(set) var history: [PlayedMove] = []
  var selected: String?
  private(set) var hint: (from: String, to: String)?
  private(set) var thinking = false
  /// Hints or takebacks make the game unrated.
  private(set) var assisted = false
  private var botTask: Task<Void, Never>?

  var you: Side { record.you ?? .white }
  var elo: Int { record.botElo ?? 800 }
  var isOver: Bool { record.result != "*" }
  var yourTurn: Bool { rules.sideToMove == you && !isOver && !thinking }
  var lastMove: (from: String, to: String)? { history.last.map { ($0.from, $0.to) } }
  var targets: Set<String> { selected.map { Set(rules.targets(from: $0)) } ?? [] }

  var checkSquare: String? {
    guard rules.isCheck else { return nil }
    return rules.pieces.first { $0.kind == .king && $0.side == rules.sideToMove }?.square
  }

  var status: String {
    if isOver { return resultText }
    if thinking { return "Bot is thinking" }
    return rules.isCheck ? "Check. Your move" : "Your move"
  }

  var resultText: String {
    switch record.outcome {
    case .win: "You won" + (record.endReason.map { " by \($0)" } ?? "")
    case .loss: "You lost" + (record.endReason.map { " by \($0)" } ?? "")
    case .draw: "Draw" + (record.endReason.map { " by \($0)" } ?? "")
    case .unknown: "Game over"
    }
  }

  init(elo: Int, you: Side) {
    let name = "Bot \(elo)"
    record = GameRecord(
      source: .bot, white: you == .white ? "You" : name, black: you == .black ? "You" : name, you: you, botElo: elo)
    rules = Rules()!
  }

  /// Resume a saved unfinished game.
  init?(resume g: GameRecord) {
    guard let r = replay(g.moves, from: g.startFEN), var rules = Rules(fen: g.startFEN) else { return nil }
    for m in g.moves { rules.play(m) }
    record = g
    self.rules = rules
    history = r.moves
  }

  /// Call when the view appears: the bot moves first if you're Black.
  func begin() {
    if rules.sideToMove != you && !isOver { botMove() }
  }

  // MARK: Input

  func tap(_ square: String) {
    guard yourTurn else { return }
    if let s = selected, s != square, rules.targets(from: s).contains(square) {
      move(from: s, to: square)
      return
    }
    if let p = rules.piece(at: square), p.side == you {
      selected = selected == square ? nil : square
      if selected != nil { Haptics.pickUp() }
    } else {
      selected = nil
    }
  }

  func drop(from: String, to: String) {
    guard yourTurn, rules.targets(from: from).contains(to) else {
      selected = nil
      return
    }
    move(from: from, to: to)
  }

  private func move(from: String, to: String) {
    let promo = rules.isPromotion(from: from, to: to) ? "q" : ""
    guard let m = rules.play(from + to + promo) else { return }
    selected = nil
    hint = nil
    apply(m)
    if !isOver { botMove() }
  }

  private func apply(_ m: PlayedMove) {
    history.append(m)
    record.moves.append(m.uci)
    m.captured != nil ? Haptics.capture() : Haptics.drop()
    checkEnd()
    persist()
  }

  private func botMove() {
    thinking = true
    let fen = rules.fen
    let elo = elo
    botTask = Task {
      // a short beat so the bot doesn't feel instant at low levels
      async let pause: Void = Task.sleep(for: .milliseconds(350))
      let uci = try? await Bot.move(fen: fen, elo: elo)
      _ = try? await pause
      guard !Task.isCancelled else { return }
      thinking = false
      if let uci, rules.fen == fen, let m = rules.play(uci) { apply(m) }
    }
  }

  private func checkEnd() {
    switch rules.status {
    case .checkmate(let winner):
      finish(result: winner == .white ? "1-0" : "0-1", reason: "checkmate")
    case .draw(let reason):
      finish(result: "1/2-1/2", reason: reason)
    case .ongoing:
      break
    }
  }

  private func finish(result: String, reason: String) {
    record.result = result
    record.endReason = reason
    thinking = false
    botTask?.cancel()
  }

  // MARK: Actions

  /// Undo your last move (and the bot's reply).
  func takeback() {
    guard !isOver, !history.isEmpty else { return }
    botTask?.cancel()
    StockfishEngine.shared.stop()
    thinking = false
    assisted = true
    var n = rules.sideToMove == you ? 2 : 1
    if history.count < n { n = history.count }
    history.removeLast(n)
    record.moves.removeLast(n)
    var r = Rules(fen: record.startFEN)!
    for m in record.moves { r.play(m) }
    rules = r
    selected = nil
    hint = nil
    persist()
    if rules.sideToMove != you { botMove() }
  }

  func showHint() {
    guard yourTurn else { return }
    let fen = rules.fen
    assisted = true
    Task {
      if let u = try? await Bot.hint(fen: fen), rules.fen == fen {
        hint = (String(u.prefix(2)), String(u.dropFirst(2).prefix(2)))
      }
    }
  }

  func resign() {
    guard !isOver else { return }
    botTask?.cancel()
    StockfishEngine.shared.stop()
    finish(result: you == .white ? "0-1" : "1-0", reason: "resignation")
    persist()
  }

  /// Rated result lands once, saved to history.
  func finalize(in app: AppModel) -> GameRecord {
    var g = record
    if !assisted { app.finishRated(&g) }
    record = g
    app.save(g)
    app.library.saveCurrent(nil)
    return g
  }

  private func persist() {
    // the unfinished game survives the app being closed
    if !isOver { UserDefaultsBridge.saveCurrent(record) }
  }
}

/// Small indirection so PlayModel doesn't need the whole AppModel to save the game in progress.
enum UserDefaultsBridge {
  static func saveCurrent(_ g: GameRecord) { Library.appDefault().saveCurrent(g) }
}
