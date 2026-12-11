// Stockfish runs in-process (see Packages/Stockfish). One search at a time; callers queue.
import Foundation
import StockfishCore

public struct EngineLine: Sendable {
  public var score: Score  // White's view
  public var pv: [String]
  public var depth: Int
}

public struct SearchResult: Sendable {
  public var bestMove: String?
  public var lines: [EngineLine]
  public var score: Score { lines.first?.score ?? .cp(0) }
}

public struct SearchRequest: Sendable {
  public var fen: String
  public var movetime: Int?
  public var depth: Int?
  public var multipv: Int = 1
  public var limitElo: Int? = nil
  public var skill: Int = 20

  public init(fen: String, movetime: Int? = nil, depth: Int? = nil, multipv: Int = 1, limitElo: Int? = nil, skill: Int = 20) {
    self.fen = fen
    self.movetime = movetime
    self.depth = depth
    self.multipv = multipv
    self.limitElo = limitElo
    self.skill = skill
  }
}

public enum EngineError: Error {
  case netMissing(String)
}

/// Line pump from the C bridge. Callbacks arrive in order on an engine thread.
final class LineSink: @unchecked Sendable {
  private let lock = NSLock()
  private var handler: ((String) -> Void)?

  func set(_ h: ((String) -> Void)?) {
    lock.lock()
    handler = h
    lock.unlock()
  }

  func receive(_ line: String) {
    lock.lock()
    let h = handler
    lock.unlock()
    h?(line)
  }
}

private let sinkCallback: sf_line_callback = { cLine, ctx in
  guard let cLine, let ctx else { return }
  Unmanaged<LineSink>.fromOpaque(ctx).takeUnretainedValue().receive(String(cString: cLine))
}

public actor StockfishEngine {
  public static let shared = StockfishEngine()

  /// Where the small NNUE net lives. The app sets this from its bundle at launch.
  nonisolated(unsafe) public static var netPath: String? = nil

  private let sink = LineSink()
  private var ready = false
  private var busy = false
  private var waiters: [CheckedContinuation<Void, Never>] = []
  private var options: [String: String] = [:]

  private func acquire() async {
    if !busy {
      busy = true
      return
    }
    await withCheckedContinuation { waiters.append($0) }
  }

  private func release() {
    if waiters.isEmpty { busy = false } else { waiters.removeFirst().resume() }
  }

  private func send(_ cmd: String) {
    cmd.withCString { sf_send($0) }
  }

  private func waitFor(_ token: String, after cmd: String) async {
    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
      sink.set { [sink] line in
        if line.hasPrefix(token) {
          sink.set(nil)
          c.resume()
        }
      }
      send(cmd)
    }
  }

  private func boot() async throws {
    guard !ready else { return }
    guard let path = Self.netPath, FileManager.default.fileExists(atPath: path) else {
      // Stockfish exits the process if its net is missing, so never start without it.
      throw EngineError.netMissing(Self.netPath ?? "(not set)")
    }
    sf_start(sinkCallback, Unmanaged.passUnretained(sink).toOpaque())
    await waitFor("uciok", after: "uci")
    send("setoption name EvalFileSmall value \(path)")
    send("setoption name Hash value 32")
    let threads = max(1, min(2, ProcessInfo.processInfo.activeProcessorCount - 1))
    send("setoption name Threads value \(threads)")
    await waitFor("readyok", after: "isready")
    ready = true
  }

  private func setOption(_ name: String, _ value: String) {
    guard options[name] != value else { return }
    options[name] = value
    send("setoption name \(name) value \(value)")
  }

  /// Stop the current search early; its result still comes back.
  public nonisolated func stop() {
    "stop".withCString { sf_send($0) }
  }

  public func newGame() async {
    await acquire()
    if ready {
      send("ucinewgame")
      await waitFor("readyok", after: "isready")
    }
    release()
  }

  public func search(_ r: SearchRequest) async throws -> SearchResult {
    await acquire()
    defer { release() }
    try await boot()

    setOption("MultiPV", String(r.multipv))
    if let elo = r.limitElo {
      setOption("UCI_LimitStrength", "true")
      setOption("UCI_Elo", String(max(1320, min(3190, elo))))
      setOption("Skill Level", "20")
    } else {
      setOption("UCI_LimitStrength", "false")
      setOption("Skill Level", String(r.skill))
    }

    let whiteToMove = r.fen.split(separator: " ").dropFirst().first != "b"
    return await withCheckedContinuation { (c: CheckedContinuation<SearchResult, Never>) in
      var lines: [Int: EngineLine] = [:]
      sink.set { [sink] line in
        if line.hasPrefix("info "), line.contains(" pv ") {
          if let (idx, l) = Self.parseInfo(line, whiteToMove: whiteToMove) { lines[idx] = l }
        } else if line.hasPrefix("bestmove") {
          sink.set(nil)
          let bm = line.split(separator: " ").dropFirst().first.map(String.init)
          let sorted = lines.keys.sorted().compactMap { lines[$0] }
          c.resume(returning: SearchResult(bestMove: bm == "(none)" ? nil : bm, lines: sorted))
        }
      }
      send("position fen \(r.fen)")
      var go = "go"
      if let d = r.depth { go += " depth \(d)" }
      if let t = r.movetime { go += " movetime \(t)" }
      if r.depth == nil && r.movetime == nil { go += " movetime 500" }
      send(go)
    }
  }

  static func parseInfo(_ line: String, whiteToMove: Bool) -> (Int, EngineLine)? {
    let t = line.split(separator: " ").map(String.init)
    if t.contains("lowerbound") || t.contains("upperbound") { return nil }
    func after(_ k: String) -> String? {
      guard let i = t.firstIndex(of: k), i + 1 < t.count else { return nil }
      return t[i + 1]
    }
    guard let si = t.firstIndex(of: "score"), si + 2 < t.count, let v = Int(t[si + 2]),
      let pvi = t.firstIndex(of: "pv")
    else { return nil }
    let sign = whiteToMove ? 1 : -1
    let score: Score = t[si + 1] == "mate" ? .mate(v * sign) : .cp(v * sign)
    let idx = Int(after("multipv") ?? "1") ?? 1
    let depth = Int(after("depth") ?? "0") ?? 0
    return (idx, EngineLine(score: score, pv: Array(t[(pvi + 1)...]), depth: depth))
  }
}
