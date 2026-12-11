// Thin wrapper over ChessKit so the rest of the app talks in FEN and UCI strings.
import ChessKit
import Foundation

public enum Side: String, Codable, Sendable {
  case white = "w", black = "b"
  public var opposite: Side { self == .white ? .black : .white }
  public var name: String { self == .white ? "White" : "Black" }
}

public enum PieceKind: String, Codable, Sendable {
  case pawn = "p", knight = "n", bishop = "b", rook = "r", queen = "q", king = "k"
  public var name: String {
    switch self {
    case .pawn: "pawn"
    case .knight: "knight"
    case .bishop: "bishop"
    case .rook: "rook"
    case .queen: "queen"
    case .king: "king"
    }
  }
  init(_ k: Piece.Kind) {
    switch k {
    case .pawn: self = .pawn
    case .knight: self = .knight
    case .bishop: self = .bishop
    case .rook: self = .rook
    case .queen: self = .queen
    case .king: self = .king
    }
  }
  var ck: Piece.Kind {
    switch self {
    case .pawn: .pawn
    case .knight: .knight
    case .bishop: .bishop
    case .rook: .rook
    case .queen: .queen
    case .king: .king
    }
  }
}

public struct BoardPiece: Hashable, Sendable {
  public let kind: PieceKind
  public let side: Side
  public let square: String
}

public struct PlayedMove: Codable, Hashable, Sendable {
  public let uci: String
  public let san: String
  public let side: Side
  public let piece: PieceKind
  public let captured: PieceKind?
  public let isCheck: Bool
  public let isMate: Bool
  public var from: String { String(uci.prefix(2)) }
  public var to: String { String(uci.dropFirst(2).prefix(2)) }
}

public enum GameStatus: Equatable, Sendable {
  case ongoing
  case checkmate(winner: Side)
  case draw(reason: String)

  public var isOver: Bool { self != .ongoing }
}

public struct Rules: Sendable {
  public static let startFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

  private var board: Board

  public init?(fen: String = Rules.startFEN) {
    guard let p = Position(fen: fen) else { return nil }
    board = Board(position: p)
  }

  public var fen: String { board.position.fen }
  public var sideToMove: Side { board.position.sideToMove == .white ? .white : .black }

  public var pieces: [BoardPiece] {
    board.position.pieces.map {
      BoardPiece(kind: PieceKind($0.kind), side: $0.color == .white ? .white : .black, square: $0.square.notation)
    }
  }

  public func piece(at square: String) -> BoardPiece? {
    guard let p = board.position.piece(at: Square(square)) else { return nil }
    return BoardPiece(kind: PieceKind(p.kind), side: p.color == .white ? .white : .black, square: square)
  }

  public var isCheck: Bool {
    if case .check = board.state { return true }
    if case .checkmate = board.state { return true }
    return false
  }

  public var status: GameStatus {
    switch board.state {
    case .checkmate:
      return .checkmate(winner: sideToMove.opposite)
    case .draw(let reason):
      switch reason {
      case .stalemate: return .draw(reason: "stalemate")
      case .insufficientMaterial: return .draw(reason: "insufficient material")
      case .repetition: return .draw(reason: "repetition")
      case .fiftyMoves: return .draw(reason: "50-move rule")
      case .agreement: return .draw(reason: "agreement")
      @unknown default: return .draw(reason: "draw")
      }
    case .check:
      return hasAnyMove ? .ongoing : .checkmate(winner: sideToMove.opposite)
    default:
      // ChessKit only flags stalemate after a move; positions loaded from FEN are checked here.
      return hasAnyMove ? .ongoing : .draw(reason: "stalemate")
    }
  }

  private var hasAnyMove: Bool {
    board.position.pieces.contains { p in
      (p.color == .white) == (sideToMove == .white) && !board.legalMoves(forPieceAt: p.square).isEmpty
    }
  }

  /// Target squares for the piece on `square` (side to move only).
  public func targets(from square: String) -> [String] {
    guard let p = piece(at: square), p.side == sideToMove, !status.isOver else { return [] }
    return board.legalMoves(forPieceAt: Square(square)).map(\.notation)
  }

  /// All legal moves in UCI, promotions expanded.
  public func legalMoves() -> [String] {
    guard !status.isOver else { return [] }
    var out: [String] = []
    for p in board.position.pieces where (p.color == .white) == (sideToMove == .white) {
      for t in board.legalMoves(forPieceAt: p.square) {
        let base = p.square.notation + t.notation
        if p.kind == .pawn && (t.rank.value == 8 || t.rank.value == 1) {
          out += ["q", "r", "b", "n"].map { base + $0 }
        } else {
          out.append(base)
        }
      }
    }
    return out
  }

  public func isPromotion(from: String, to: String) -> Bool {
    guard let p = piece(at: from), p.kind == .pawn else { return false }
    return to.hasSuffix("8") || to.hasSuffix("1")
  }

  /// Plays a UCI move. Returns nil if illegal. Pawn moves to the last rank default to a queen.
  @discardableResult
  public mutating func play(_ uci: String) -> PlayedMove? {
    guard uci.count >= 4, !status.isOver else { return nil }
    let from = String(uci.prefix(2)), to = String(uci.dropFirst(2).prefix(2))
    guard let mover = piece(at: from) else { return nil }
    guard var move = board.move(pieceAt: Square(from), to: Square(to)) else { return nil }
    if case .promotion(let m) = board.state {
      let kind = PieceKind(rawValue: uci.count > 4 ? String(uci.suffix(1)) : "q") ?? .queen
      move = board.completePromotion(of: m, to: kind.ck)
    }
    var captured: PieceKind? = nil
    if case .capture(let piece) = move.result { captured = PieceKind(piece.kind) }
    var promo = ""
    if let pp = move.promotedPiece { promo = PieceKind(pp.kind).rawValue }
    return PlayedMove(
      uci: from + to + promo,
      san: move.san,
      side: mover.side,
      piece: mover.kind,
      captured: captured,
      isCheck: move.checkState == .check || move.checkState == .checkmate,
      isMate: move.checkState == .checkmate
    )
  }

  /// SAN for a UCI move in this position without changing it.
  public func san(of uci: String) -> String? {
    var copy = self
    return copy.play(uci)?.san
  }

  public func peek(_ uci: String) -> PlayedMove? {
    var copy = self
    return copy.play(uci)
  }

  /// Parse a SAN move in this position into UCI.
  public func uci(fromSAN san: String) -> String? {
    guard let m = Move(san: san, position: board.position) else { return nil }
    var promo = ""
    if let pp = m.promotedPiece { promo = PieceKind(pp.kind).rawValue }
    return m.start.notation + m.end.notation + promo
  }
}

/// Replays a list of UCI moves from a start position.
public func replay(_ moves: [String], from fen: String = Rules.startFEN) -> (fens: [String], moves: [PlayedMove])? {
  guard var r = Rules(fen: fen) else { return nil }
  var fens = [r.fen]
  var played: [PlayedMove] = []
  for u in moves {
    guard let m = r.play(u) else { return nil }
    played.append(m)
    fens.append(r.fen)
  }
  return (fens, played)
}
