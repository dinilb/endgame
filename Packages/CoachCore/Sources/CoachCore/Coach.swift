// Plain-English coach lines from templates.
import Foundation

public struct CoachInput {
  public var cls: MoveClass
  public var fenBefore: String
  public var fenAfter: String
  public var played: PlayedMove
  public var bestUci: String?
  /// engine's best reply for the opponent after the move
  public var replyUci: String?
  public var scoreBefore: Score
  public var scoreAfter: Score
  public var drop: Double
}

public enum Coach {
  /// Mate in N for `side`, else nil.
  static func mate(_ s: Score, for side: Side) -> Int? {
    guard let m = s.mate, m != 0 else { return nil }
    return (m > 0) == (side == .white) ? abs(m) : nil
  }

  public static func line(_ i: CoachInput) -> String {
    let mover = i.played.side
    let opp = mover.opposite
    let best = i.bestUci.flatMap { Rules(fen: i.fenBefore)?.peek($0) }
    let reply = i.replyUci.flatMap { Rules(fen: i.fenAfter)?.peek($0) }
    let pct = Int(i.drop.rounded())

    switch i.cls {
    case .best:
      return i.played.isMate ? "Checkmate. Nicely done." : "Best move. It's what the engine plays too."
    case .excellent:
      return "Excellent. Almost as good as the top move."
    case .good:
      if let b = best { return "Good move. \(b.san) was a little more precise." }
      return "Good move."
    default:
      break
    }

    if let n = mate(i.scoreAfter, for: opp), mate(i.scoreBefore, for: opp) == nil {
      if let r = reply { return "This allows mate in \(n). Your opponent starts with \(r.san)." }
      return "This allows a forced mate in \(n)."
    }

    if let n = mate(i.scoreBefore, for: mover), mate(i.scoreAfter, for: mover) == nil, let b = best {
      return "You missed mate in \(n). It starts with \(b.san)."
    }

    if let r = reply, let cap = r.captured, cap != .pawn {
      let recapturedSame = best?.captured != nil && best?.to == i.played.to
      if !recapturedSame {
        if i.played.to == r.to { return "Your \(cap.name) on \(r.to) isn't safe there. \(r.san) wins it." }
        return "This leaves your \(cap.name) on \(r.to) hanging. \(r.san) wins it."
      }
    }

    if let b = best, let cap = b.captured, i.played.captured == nil {
      return "You could have taken the \(cap.name) on \(b.to) with \(b.san)."
    }

    if i.cls == .missedWin, let b = best {
      return "You were winning here. \(b.san) keeps the advantage; this lets it slip."
    }

    if let b = best, b.isCheck, !i.played.isCheck {
      return "\(b.san), with check, was much stronger."
    }

    if let r = reply, r.captured == .pawn, i.cls != .inaccuracy {
      return "This drops a pawn to \(r.san)." + (best.map { " \($0.san) was better." } ?? "")
    }

    if let b = best { return "\(b.san) was better. This gives away about \(pct)% of your winning chances." }
    return "This gives away about \(pct)% of your winning chances."
  }
}
