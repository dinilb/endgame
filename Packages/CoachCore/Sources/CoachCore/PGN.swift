// Minimal PGN reader: tags plus the main line. Comments, variations and NAGs are skipped.
import Foundation

public struct ParsedPGN: Sendable {
  public var tags: [String: String]
  public var startFEN: String
  public var moves: [String]  // uci
  public var white: String { tags["White"] ?? "White" }
  public var black: String { tags["Black"] ?? "Black" }
  public var result: String { tags["Result"] ?? "*" }
}

public enum PGNError: Error, LocalizedError {
  case empty
  case badFEN
  case illegal(String, Int)

  public var errorDescription: String? {
    switch self {
    case .empty: "No moves found. Paste the full PGN, including the moves."
    case .badFEN: "The FEN tag in this PGN isn't a valid position."
    case .illegal(let san, let ply): "Move \(ply / 2 + 1) (\(san)) isn't legal here, so the PGN can't be read."
    }
  }
}

public enum PGN {
  public static func parse(_ text: String) throws -> ParsedPGN {
    var tags: [String: String] = [:]
    var body = ""
    for raw in text.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n") {
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.hasPrefix("["), line.hasSuffix("]"), let sp = line.firstIndex(of: " ") {
        let key = String(line[line.index(after: line.startIndex)..<sp])
        var val = String(line[line.index(after: sp)..<line.index(before: line.endIndex)])
        val = val.trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
        tags[key] = val
      } else {
        body += line + " "
      }
    }
    // strip {comments}, ;comments, (variations, nested) and $NAGs
    var clean = ""
    var depth = 0
    var inBrace = false
    var inSemi = false
    for ch in body {
      if inSemi { if ch == "\n" { inSemi = false }; continue }
      if inBrace { if ch == "}" { inBrace = false }; continue }
      switch ch {
      case "{": inBrace = true
      case ";": inSemi = true
      case "(": depth += 1
      case ")": depth = max(0, depth - 1)
      default: if depth == 0 { clean.append(ch) }
      }
    }
    let startFEN = tags["FEN"] ?? Rules.startFEN
    guard var rules = Rules(fen: startFEN) else { throw PGNError.badFEN }
    var moves: [String] = []
    for tok in clean.split(whereSeparator: { $0 == " " || $0 == "\t" }) {
      var t = String(tok)
      if t.hasPrefix("$") || ["1-0", "0-1", "1/2-1/2", "*"].contains(t) { continue }
      // "12." / "12..." / "12.e4"
      if let dot = t.lastIndex(of: "."), t[t.startIndex..<dot].allSatisfy({ $0.isNumber || $0 == "." }) {
        t = String(t[t.index(after: dot)...])
      }
      t = t.trimmingCharacters(in: CharacterSet(charactersIn: "!?"))
      t = t.replacingOccurrences(of: "0-0-0", with: "O-O-O").replacingOccurrences(of: "0-0", with: "O-O")
      if t.isEmpty { continue }
      guard let u = rules.uci(fromSAN: t) ?? rules.uci(fromSAN: t.replacingOccurrences(of: "+", with: "").replacingOccurrences(of: "#", with: "")),
        rules.play(u) != nil
      else { throw PGNError.illegal(t, moves.count) }
      moves.append(u)
    }
    guard !moves.isEmpty else { throw PGNError.empty }
    // no Result tag: take it from the final position, or from a trailing result token
    if tags["Result"] == nil || tags["Result"] == "*" {
      if case .checkmate(let winner) = rules.status {
        tags["Result"] = winner == .white ? "1-0" : "0-1"
      } else if case .draw = rules.status {
        tags["Result"] = "1/2-1/2"
      } else if let last = clean.split(separator: " ").last.map(String.init), ["1-0", "0-1", "1/2-1/2"].contains(last) {
        tags["Result"] = last
      }
    }
    return ParsedPGN(tags: tags, startFEN: startFEN, moves: moves)
  }

  /// Export a game as PGN.
  public static func export(white: String, black: String, result: String, date: Date, moves: [String], startFEN: String = Rules.startFEN) -> String {
    let df = DateFormatter()
    df.dateFormat = "yyyy.MM.dd"
    var out = "[Event \"Casual game\"]\n[Date \"\(df.string(from: date))\"]\n[White \"\(white)\"]\n[Black \"\(black)\"]\n[Result \"\(result)\"]\n"
    if startFEN != Rules.startFEN { out += "[SetUp \"1\"]\n[FEN \"\(startFEN)\"]\n" }
    out += "\n"
    guard let (_, played) = replay(moves, from: startFEN) else { return out + result }
    var parts: [String] = []
    let blackFirst = startFEN.contains(" b ")
    for (i, m) in played.enumerated() {
      let n = (i + (blackFirst ? 1 : 0)) / 2 + 1
      if m.side == .white { parts.append("\(n). \(m.san)") } else if i == 0 { parts.append("\(n)... \(m.san)") } else { parts.append(m.san) }
    }
    return out + parts.joined(separator: " ") + " " + result + "\n"
  }
}
