// BoardView.swift: the chess board. Pure view: give it pieces and marks, get taps and drops back.
// Spec: design/DESIGN.md "Board". Pieces: Assets "wK"..."bP" (design/pieces/cburnett), glyph fallback.

import SwiftUI
import CoachCore

struct BoardArrow: Hashable, Identifiable {
    enum Style: Hashable { case best, played, user }
    var from: String
    var to: String
    var style: Style
    var id: String { "\(from)\(to)\(style)" }

    var color: Color {
        switch style {
        case .best: Theme.Board.arrowBest
        case .played: Theme.Board.arrowPlayed
        case .user: Theme.Board.arrowUser
        }
    }
}

struct BoardView: View {
    var pieces: [BoardPiece]
    var orientation: Side = .white
    var lastMove: (from: String, to: String)? = nil
    var selected: String? = nil
    /// Squares the selected piece can move to.
    var targets: Set<String> = []
    /// King square to tint red.
    var check: String? = nil
    var arrows: [BoardArrow] = []
    /// Classification badge on a square's top-right corner (review, puzzles).
    var badge: (square: String, kind: MoveClass)? = nil
    var showCoordinates = true
    var interactive = true
    var onTap: (String) -> Void = { _ in }
    var onDrop: (_ from: String, _ to: String) -> Void = { _, _ in }

    @State private var tokens: [PieceToken] = []
    @State private var drag: (square: String, location: CGPoint)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let sq = side / 8
            ZStack(alignment: .topLeading) {
                squares(sq: sq)
                arrowLayer(sq: sq)
                ForEach(tokens) { token in
                    let isDragged = drag?.square == token.square
                    PieceImage(kind: token.kind, side: token.side)
                        .frame(width: sq, height: sq)
                        .scaleEffect(isDragged ? 1.18 : 1)
                        .position(isDragged ? drag!.location : center(token.square, sq: sq))
                        .zIndex(isDragged ? 10 : 1)
                        .allowsHitTesting(false)
                }
                if let badge {
                    ClassificationBadge(kind: badge.kind, size: max(22, sq * 0.42))
                        .position(badgePoint(badge.square, sq: sq))
                        .zIndex(11)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: side, height: side)
            .clipShape(.rect(cornerRadius: Theme.Board.radius, style: .continuous))
            .contentShape(Rectangle())
            .gesture(dragGesture(sq: sq), including: interactive ? .all : .subviews)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Chess board")
            .overlay { accessibilityGrid(sq: sq) }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { tokens = PieceToken.diff(old: [], new: pieces) }
        .onChange(of: pieces) { _, new in
            withAnimation(reduceMotion ? nil : Theme.Motion.piece) {
                tokens = PieceToken.diff(old: tokens, new: new)
            }
        }
    }

    // MARK: Squares and marks

    private func squares(sq: CGFloat) -> some View {
        Canvas { ctx, _ in
            for file in 0..<8 {
                for rank in 0..<8 {
                    let name = Self.name(file: file, rank: rank)
                    let r = rect(name, sq: sq)
                    let light = (file + rank) % 2 == 1
                    ctx.fill(Path(r), with: .color(light ? Theme.Board.light : Theme.Board.dark))
                    if let lastMove, name == lastMove.from || name == lastMove.to {
                        ctx.fill(Path(r), with: .color(Theme.Board.lastMove))
                    }
                    if name == selected {
                        ctx.fill(Path(r), with: .color(Theme.Board.selected))
                    }
                    if name == check {
                        ctx.fill(Path(ellipseIn: r.insetBy(dx: sq * 0.04, dy: sq * 0.04)),
                                 with: .radialGradient(Gradient(colors: [Theme.Board.check, .clear]),
                                                       center: CGPoint(x: r.midX, y: r.midY),
                                                       startRadius: 0, endRadius: sq * 0.62))
                    }
                    if targets.contains(name) {
                        let occupied = pieces.contains { $0.square == name }
                        if occupied {
                            let inset = sq * 0.08
                            ctx.stroke(Path(ellipseIn: r.insetBy(dx: inset, dy: inset)),
                                       with: .color(Theme.Board.legalMark), lineWidth: sq * 0.08)
                        } else {
                            let d = sq * 0.3
                            ctx.fill(Path(ellipseIn: CGRect(x: r.midX - d / 2, y: r.midY - d / 2, width: d, height: d)),
                                     with: .color(Theme.Board.legalMark))
                        }
                    }
                    if showCoordinates {
                        let ink = light ? Theme.Board.dark : Theme.Board.light
                        let font = Font.system(size: max(8, sq * 0.2), weight: .semibold)
                        if isBottomRow(rank) {
                            ctx.draw(Text(String(Self.files[file])).font(font).foregroundStyle(ink),
                                     at: CGPoint(x: r.maxX - sq * 0.1, y: r.maxY - sq * 0.14), anchor: .center)
                        }
                        if isLeftColumn(file) {
                            ctx.draw(Text("\(rank + 1)").font(font).foregroundStyle(ink),
                                     at: CGPoint(x: r.minX + sq * 0.1, y: r.minY + sq * 0.14), anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private func arrowLayer(sq: CGFloat) -> some View {
        Canvas { ctx, _ in
            for arrow in arrows {
                let a = center(arrow.from, sq: sq), b = center(arrow.to, sq: sq)
                let dx = b.x - a.x, dy = b.y - a.y
                let len = max(hypot(dx, dy), 1)
                let ux = dx / len, uy = dy / len
                let head = sq * Theme.Board.arrowHead
                let halfW = sq * 0.32
                let start = CGPoint(x: a.x + ux * sq * 0.2, y: a.y + uy * sq * 0.2)
                let tip = CGPoint(x: b.x - ux * sq * 0.08, y: b.y - uy * sq * 0.08)
                let base = CGPoint(x: tip.x - ux * head, y: tip.y - uy * head)
                var shaft = Path()
                shaft.move(to: start)
                shaft.addLine(to: base)
                ctx.stroke(shaft, with: .color(arrow.color),
                           style: StrokeStyle(lineWidth: sq * Theme.Board.arrowShaft, lineCap: .round))
                var tri = Path()
                tri.move(to: tip)
                tri.addLine(to: CGPoint(x: base.x - uy * halfW, y: base.y + ux * halfW))
                tri.addLine(to: CGPoint(x: base.x + uy * halfW, y: base.y - ux * halfW))
                tri.closeSubpath()
                ctx.fill(tri, with: .color(arrow.color))
            }
        }
        .allowsHitTesting(false)
        .animation(Theme.Motion.fade, value: arrows)
    }

    // MARK: Gestures

    private func dragGesture(sq: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { g in
                let startSquare = square(at: g.startLocation, sq: sq)
                if drag == nil {
                    guard let startSquare, pieces.contains(where: { $0.square == startSquare }) else { return }
                    if hypot(g.translation.width, g.translation.height) < 6 { return }
                    if selected != startSquare { onTap(startSquare) }  // select so targets show
                    drag = (startSquare, g.location)
                } else {
                    drag?.location = g.location
                }
            }
            .onEnded { g in
                if let d = drag {
                    drag = nil
                    if let to = square(at: g.location, sq: sq), to != d.square {
                        onDrop(d.square, to)
                    }
                } else if let s = square(at: g.location, sq: sq) {
                    onTap(s)
                }
            }
    }

    // MARK: Geometry

    static let files = Array("abcdefgh")
    static func name(file: Int, rank: Int) -> String { "\(files[file])\(rank + 1)" }

    private func isBottomRow(_ rank: Int) -> Bool { orientation == .white ? rank == 0 : rank == 7 }
    private func isLeftColumn(_ file: Int) -> Bool { orientation == .white ? file == 0 : file == 7 }

    private func grid(_ name: String) -> (col: Int, row: Int)? {
        guard name.count == 2, let f = Self.files.firstIndex(of: name.first!),
              let r = Int(String(name.last!)), (1...8).contains(r) else { return nil }
        let rank = r - 1
        return orientation == .white ? (f, 7 - rank) : (7 - f, rank)
    }

    private func rect(_ name: String, sq: CGFloat) -> CGRect {
        guard let g = grid(name) else { return .zero }
        return CGRect(x: CGFloat(g.col) * sq, y: CGFloat(g.row) * sq, width: sq, height: sq)
    }

    private func center(_ name: String, sq: CGFloat) -> CGPoint {
        let r = rect(name, sq: sq)
        return CGPoint(x: r.midX, y: r.midY)
    }

    private func badgePoint(_ name: String, sq: CGFloat) -> CGPoint {
        let r = rect(name, sq: sq)
        let s = max(22, sq * 0.42) / 2
        // Keep inside the board on the top and right edges.
        return CGPoint(x: min(r.maxX - s * 0.35, sq * 8 - s), y: max(r.minY + s * 0.35, s))
    }

    private func square(at p: CGPoint, sq: CGFloat) -> String? {
        let col = Int(p.x / sq), row = Int(p.y / sq)
        guard (0..<8).contains(col), (0..<8).contains(row) else { return nil }
        let file = orientation == .white ? col : 7 - col
        let rank = orientation == .white ? 7 - row : row
        return Self.name(file: file, rank: rank)
    }

    // MARK: VoiceOver: one button per square

    private func accessibilityGrid(sq: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<64, id: \.self) { i in
                let name = Self.name(file: i % 8, rank: i / 8)
                let r = rect(name, sq: sq)
                Color.clear
                    .frame(width: sq, height: sq)
                    .offset(x: r.minX, y: r.minY)
                    .accessibilityElement()
                    .accessibilityLabel(accessibilityText(name))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onTap(name) }
                    .allowsHitTesting(false)
            }
        }
        .frame(width: sq * 8, height: sq * 8, alignment: .topLeading)
    }

    private func accessibilityText(_ name: String) -> String {
        guard let p = pieces.first(where: { $0.square == name }) else {
            return targets.contains(name) ? "\(name), can move here" : name
        }
        return "\(name), \(p.side.name.lowercased()) \(p.kind.name)"
    }
}

// MARK: - Piece art

struct PieceImage: View {
    let kind: PieceKind
    let side: Side

    private var assetName: String {
        let k: String
        switch kind {
        case .king: k = "K"
        case .queen: k = "Q"
        case .rook: k = "R"
        case .bishop: k = "B"
        case .knight: k = "N"
        case .pawn: k = "P"
        }
        return (side == .white ? "w" : "b") + k
    }

    var body: some View {
        #if canImport(UIKit)
        if UIImage(named: assetName) != nil {
            Image(assetName).resizable().interpolation(.high).scaledToFit().padding(1)
        } else {
            fallback
        }
        #elseif os(macOS)
        if let dir = PieceImage.svgDirectory, let img = NSImage(contentsOfFile: "\(dir)/\(assetName).svg") {
            Image(nsImage: img).resizable().interpolation(.high).scaledToFit().padding(1)
        } else {
            fallback
        }
        #else
        fallback
        #endif
    }

    #if os(macOS)
    /// macOS render checks only: folder holding the cburnett SVGs.
    nonisolated(unsafe) static var svgDirectory: String?
    #endif

    /// Text glyph fallback until the cburnett assets are in the catalog.
    private var fallback: some View {
        let glyph: String = switch kind {
        case .king: "♚"
        case .queen: "♛"
        case .rook: "♜"
        case .bishop: "♝"
        case .knight: "♞"
        case .pawn: "♟"
        }
        return GeometryReader { g in
            ZStack {
                if side == .white {
                    Text(glyph).foregroundStyle(Color(hex: 0x1B1A19)).scaleEffect(1.08)
                    Text(glyph).foregroundStyle(Color(hex: 0xFBFAF7))
                } else {
                    Text(glyph).foregroundStyle(Color(hex: 0x1B1A19))
                }
            }
            .font(.system(size: g.size.width * 0.8))
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

// MARK: - Stable identity so moved pieces slide instead of blinking

struct PieceToken: Identifiable, Hashable {
    let id: UUID
    var kind: PieceKind
    var side: Side
    var square: String

    static func diff(old: [PieceToken], new: [BoardPiece]) -> [PieceToken] {
        var pool = old
        var result: [PieceToken] = []
        var unmatched: [BoardPiece] = []
        // 1. Same piece still on the same square.
        for p in new {
            if let i = pool.firstIndex(where: { $0.square == p.square && $0.kind == p.kind && $0.side == p.side }) {
                result.append(pool.remove(at: i))
            } else {
                unmatched.append(p)
            }
        }
        // 2. Same kind and colour moved: nearest leftover token slides over.
        //    (Promotion: a pawn token of that colour becomes the new piece.)
        for p in unmatched {
            let candidates = pool.indices.filter { pool[$0].side == p.side && (pool[$0].kind == p.kind) }
            let promo = pool.indices.filter { pool[$0].side == p.side && pool[$0].kind == .pawn }
            if let i = (candidates.isEmpty ? promo : candidates).min(by: { dist(pool[$0].square, p.square) < dist(pool[$1].square, p.square) }) {
                var t = pool.remove(at: i)
                t.square = p.square
                t.kind = p.kind
                result.append(t)
            } else {
                result.append(PieceToken(id: UUID(), kind: p.kind, side: p.side, square: p.square))
            }
        }
        return result
    }

    private static func dist(_ a: String, _ b: String) -> Int {
        let fa = Int(a.first!.asciiValue!), fb = Int(b.first!.asciiValue!)
        let ra = Int(a.last!.asciiValue!), rb = Int(b.last!.asciiValue!)
        return abs(fa - fb) + abs(ra - rb)
    }
}
