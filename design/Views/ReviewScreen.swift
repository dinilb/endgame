// ReviewScreen.swift: full game review driven by CoachCore's GameReview.
// Spec: design/DESIGN.md screen 4.

import SwiftUI
import CoachCore

struct ReviewScreen: View {
    let review: GameReview
    /// Which side the player was.
    var you: Side = .white
    var opponentName: String = "Bot"
    /// Turn the current mistake into a puzzle (my blunders).
    var onRetry: ((PlyReview) -> Void)? = nil
    /// Open on the player's first mistake instead of the start position.
    var startAtFirstMistake = false

    /// Position index: 0 = start, n = after ply n.
    @State private var index = 0
    @State private var showBest = true
    @State private var showMoves = false

    private var plies: [PlyReview] { review.plies }
    private var current: PlyReview? { index > 0 && index <= plies.count ? plies[index - 1] : nil }
    private var fen: String {
        if let current { return current.fenAfter }
        return plies.first?.fenBefore ?? Rules.startFEN
    }
    private var rules: Rules? { Rules(fen: fen) }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.xs) {
                header
                EvalGraph(points: graphPoints, current: $index, height: 76)
                boardRow
                coach
                controls
            }
            .padding(.top, Theme.Space.xs)
            .padding(.bottom, Theme.Space.xl)
            .padding(.horizontal, Theme.Space.margin)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("Review")
        .inlineNavTitle()
        .toolbar {
            ToolbarItem(placement: .trailingBar) {
                Button { showMoves = true } label: { Image(systemName: "list.number") }
                    .accessibilityLabel("All moves")
            }
        }
        .onAppear {
            if startAtFirstMistake, index == 0, let n = nextMistake { index = n }
        }
        .sheet(isPresented: $showMoves) { movesSheet.presentationDetents([.medium, .large]) }
        .onChange(of: index) { _, i in
            if i > 0, plies[i - 1].cls == .blunder, plies[i - 1].side == you { Haptics.blunder() }
        }
    }

    // MARK: Header: accuracy + error counts

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(alignment: .bottom, spacing: Theme.Space.xl) {
                accuracy("You", review.accuracy(you), strong: true)
                accuracy(opponentName, review.accuracy(you.opposite), strong: false)
                Spacer(minLength: 0)
            }
            HStack(spacing: Theme.Space.s) {
                ForEach([MoveClass.inaccuracy, .mistake, .blunder], id: \.self) { k in
                    let n = review.count(k, side: you)
                    HStack(spacing: 5) {
                        ClassificationBadge(kind: k, size: 18)
                        Text(verbatim: "\(n) \(n == 1 ? k.title.lowercased() : (k == .inaccuracy ? "inaccuracies" : k.title.lowercased() + "s"))")
                            .font(Theme.Font.caption.monospacedDigit())
                            .foregroundStyle(n == 0 ? Theme.inkFaint : Theme.inkSoft)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func accuracy(_ who: String, _ value: Double?, strong: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(who).captionStyle().lineLimit(1)
            Text(value.map { String(format: "%.1f", $0) } ?? "–")
                .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(strong ? Theme.ink : Theme.inkSoft)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(who) accuracy \(value.map { String(format: "%.1f", $0) } ?? "unknown")")
    }

    // MARK: Board + eval bar

    private var boardRow: some View {
        HStack(spacing: Theme.Space.xs) {
            let score = index < review.scores.count ? review.scores[index] : Score()
            EvalBar(score: Double(score.cp ?? 0) / 100, mate: score.mate, flipped: you == .black)
            BoardView(
                pieces: rules?.pieces ?? [],
                orientation: you,
                lastMove: current.map { (String($0.uci.prefix(2)), String($0.uci.dropFirst(2).prefix(2))) },
                check: checkSquare,
                arrows: arrows,
                badge: current.map { ($0.uci.dropFirst(2).prefix(2).description, $0.cls) },
                interactive: false
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var checkSquare: String? {
        guard let rules, rules.isCheck else { return nil }
        return rules.pieces.first { $0.kind == .king && $0.side == rules.sideToMove }?.square
    }

    private var arrows: [BoardArrow] {
        guard let p = current, showBest, let best = p.bestUci, best != p.uci, p.cls != .best else { return [] }
        return [BoardArrow(from: String(best.prefix(2)), to: String(best.dropFirst(2).prefix(2)), style: .best)]
    }

    // MARK: Coach line

    @ViewBuilder private var coach: some View {
        if let p = current {
            CoachLine(
                kind: p.cls,
                move: moveNumber(p),
                message: p.coach,
                bestLine: (p.cls != .best && p.bestSan != nil && p.bestSan != p.san) ? p.bestSan : nil,
                onShowBest: { withAnimation(Theme.Motion.fade) { showBest.toggle() } },
                onRetry: (p.cls.isError && p.side == you && onRetry != nil) ? { onRetry?(p) } : nil
            )
            .id(p.ply)
            .transition(.opacity)
        } else {
            Text("Drag the graph or tap next to step through the game.")
                .font(Theme.Font.callout)
                .foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
        }
    }

    private func moveNumber(_ p: PlyReview) -> String {
        let n = p.ply / 2 + 1  // ply is 0-based
        return p.side == .white ? "\(n). \(p.san)" : "\(n)… \(p.san)"
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: Theme.Space.xs) {
            HStack(spacing: Theme.Space.xs) {
                Button { step(-1) } label: { Image(systemName: "chevron.left").font(.headline) }
                    .buttonStyle(.secondary).frame(width: 64)
                    .disabled(index == 0)
                    .accessibilityLabel("Previous move")
                Button { jumpToNextMistake() } label: { Label("Next mistake", systemImage: "forward.end") }
                    .buttonStyle(.secondary)
                    .disabled(nextMistake == nil)
                Button { step(1) } label: { Image(systemName: "chevron.right").font(.headline) }
                    .buttonStyle(.secondary).frame(width: 64)
                    .disabled(index >= plies.count)
                    .accessibilityLabel("Next move")
            }
        }
        .padding(.top, Theme.Space.xxs)
    }

    private var nextMistake: Int? {
        plies.firstIndex { $0.ply >= index && $0.side == you && $0.cls.isError }.map { $0 + 1 }
    }

    private func step(_ d: Int) {
        let n = min(max(index + d, 0), plies.count)
        guard n != index else { return }
        index = n
        Haptics.pickUp()
    }

    private func jumpToNextMistake() {
        if let n = nextMistake { index = n }
    }

    // MARK: Graph data

    private var graphPoints: [EvalPoint] {
        review.scores.enumerated().map { i, s in
            let pawns: Double = s.mate.map { $0 >= 0 ? 6 : -6 } ?? Double(s.cp ?? 0) / 100
            let kind: MoveClass? = i > 0 && i <= plies.count && plies[i - 1].side == you ? plies[i - 1].cls : nil
            return EvalPoint(ply: i, score: pawns, kind: kind)
        }
    }

    // MARK: All moves sheet

    private var movesSheet: some View {
        NavigationStack {
            List {
                ForEach(Array(stride(from: 0, to: plies.count, by: 2)), id: \.self) { i in
                    HStack(spacing: Theme.Space.s) {
                        Text("\(i / 2 + 1).")
                            .font(Theme.Font.moveText)
                            .foregroundStyle(Theme.inkFaint)
                            .frame(width: 34, alignment: .trailing)
                        moveCell(i)
                        if i + 1 < plies.count { moveCell(i + 1) } else { Spacer() }
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.ground)
            .navigationTitle("Moves")
            .inlineNavTitle()
        }
    }

    private func moveCell(_ i: Int) -> some View {
        let p = plies[i]
        let on = index == i + 1
        return Button {
            index = i + 1
            showMoves = false
        } label: {
            HStack(spacing: 6) {
                Text(p.san).font(Theme.Font.moveText).foregroundStyle(Theme.ink)
                if p.cls != .good { ClassificationBadge(kind: p.cls, size: 16) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(on ? Theme.accentSoft : .clear, in: .rect(cornerRadius: 9))
        }
        .buttonStyle(.plain)
    }
}
