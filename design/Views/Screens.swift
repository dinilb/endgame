// Screens.swift: every screen except Review, as plain views.
// They take values and closures; the builder owns state, storage and engine calls.
// Spec: design/DESIGN.md "Screens".

import SwiftUI
import CoachCore

// MARK: - Small shared models (swap for the builder's own types if they exist)

struct GameSummary: Identifiable, Hashable {
    enum Result: Hashable { case win, loss, draw }
    var id: UUID = UUID()
    var opponent: String          // "Level 6"
    var result: Result
    var accuracy: Double?
    var moves: Int
    var opening: String?
    var date: Date
    var inaccuracies = 0, mistakes = 0, blunders = 0

    var resultWord: String {
        switch result {
        case .win: "Won against \(opponent)"
        case .loss: "Lost to \(opponent)"
        case .draw: "Draw with \(opponent)"
        }
    }

    var resultColor: Color {
        switch result {
        case .win: Theme.win
        case .loss: Theme.loss
        case .draw: Theme.inkSoft
        }
    }
}

struct BlunderItem: Identifiable, Hashable {
    var id: UUID = UUID()
    var fen: String
    var moveLabel: String         // "Move 23, vs Level 6"
    var kind: MoveClass
    var fixed: Bool
}

// MARK: - Home

struct HomeScreen: View {
    var rating: Int?
    /// Last ~30 ratings, oldest first.
    var ratingHistory: [Int] = []
    var puzzleRating: Int
    var puzzleStreak: Int
    var blundersLeft: Int
    var lastGame: GameSummary?
    var onPlay: () -> Void
    var onPuzzles: () -> Void
    var onBlunders: () -> Void
    var onReviewLast: () -> Void
    var onAbout: () -> Void

    private var monthDelta: Int? {
        guard let first = ratingHistory.first, let last = ratingHistory.last, ratingHistory.count > 1 else { return nil }
        return last - first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ratingBlock
                    .padding(.top, Theme.Space.l)
                PrimaryButton("Play a bot", action: onPlay)
                    .padding(.top, Theme.Space.xl)
                HStack(spacing: Theme.Space.s) {
                    tile("Puzzles", value: "\(puzzleRating)",
                         caption: puzzleStreak > 0 ? "\(puzzleStreak) day streak" : "Unlimited, free",
                         action: onPuzzles)
                    tile("Your blunders", value: "\(blundersLeft)",
                         caption: blundersLeft == 1 ? "left to fix" : "left to fix",
                         action: onBlunders)
                }
                .padding(.top, Theme.Space.s)
                if let g = lastGame {
                    Text("Last game").captionStyle()
                        .padding(.horizontal, 4)
                        .padding(.top, Theme.Space.xl)
                        .padding(.bottom, Theme.Space.xs)
                    LastGameCard(game: g, onReview: onReviewLast)
                }
            }
            .padding(.horizontal, Theme.Space.margin)
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("Today")
        .toolbar {
            ToolbarItem(placement: .trailingBar) {
                Button(action: onAbout) { Image(systemName: "gearshape") }
                    .accessibilityLabel("About")
            }
        }
    }

    @ViewBuilder private var ratingBlock: some View {
        if let rating {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(String(rating))
                        .font(Theme.Font.hero)
                        .kerning(-3)
                        .foregroundStyle(Theme.accent)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text(ratingCaption).captionStyle()
                }
                Spacer(minLength: Theme.Space.s)
                if ratingHistory.count > 2 {
                    Sparkline(values: ratingHistory)
                        .frame(width: 110, height: 32)
                        .padding(.bottom, 22)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("No rating yet")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text("Play your first game to get a rating.").captionStyle()
            }
        }
    }

    private var ratingCaption: String {
        guard let d = monthDelta, d != 0 else { return "Your rating" }
        return d > 0 ? "Your rating, up \(d) this month" : "Your rating, down \(-d) this month"
    }

    private func tile(_ title: String, value: String, caption: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.Font.headline).foregroundStyle(Theme.ink)
                Text(value)
                    .font(.system(.title, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(Theme.ink)
                    .padding(.top, Theme.Space.xs)
                Text(caption).captionStyle()
            }
            .card()
        }
        .buttonStyle(PressableStyle())
    }
}

struct LastGameCard: View {
    let game: GameSummary
    var onReview: () -> Void

    var body: some View {
        Button(action: onReview) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(game.resultWord).font(Theme.Font.headline).foregroundStyle(Theme.ink)
                        Text(subtitle).captionStyle().lineLimit(1)
                    }
                    Spacer()
                    if let a = game.accuracy {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(String(format: "%.1f", a))
                                .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                                .foregroundStyle(Theme.ink)
                            Text("accuracy").captionStyle()
                        }
                    }
                }
                HStack(spacing: Theme.Space.s) {
                    count(.inaccuracy, game.inaccuracies)
                    count(.mistake, game.mistakes)
                    count(.blunder, game.blunders)
                    Spacer()
                    Text("Review").font(Theme.Font.headline).foregroundStyle(Theme.accent)
                }
            }
            .card()
        }
        .buttonStyle(PressableStyle())
    }

    private var subtitle: String {
        var parts: [String] = []
        if let o = game.opening { parts.append(o) }
        parts.append("\(game.moves) moves")
        parts.append(game.date.formatted(.relative(presentation: .named)))
        return parts.joined(separator: ", ")
    }

    private func count(_ k: MoveClass, _ n: Int) -> some View {
        HStack(spacing: 5) {
            ClassificationBadge(kind: k, size: 18)
            Text("\(n)").font(Theme.Font.callout.monospacedDigit()).foregroundStyle(Theme.inkSoft)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(n) \(k.title.lowercased())")
    }
}

struct Sparkline: View {
    let values: [Int]
    var body: some View {
        GeometryReader { g in
            let lo = Double(values.min() ?? 0), hi = Double(values.max() ?? 1)
            let span = max(hi - lo, 1)
            Path { p in
                for (i, v) in values.enumerated() {
                    let pt = CGPoint(x: g.size.width * CGFloat(i) / CGFloat(max(values.count - 1, 1)),
                                     y: g.size.height * (1 - CGFloat((Double(v) - lo) / span)))
                    i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                }
            }
            .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }
}

/// Subtle press feedback for tappable cards.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(Theme.Motion.fade, value: configuration.isPressed)
    }
}

// MARK: - Play setup (sheet)

enum ColourChoice: Hashable { case white, random, black }
enum TimeChoice: Hashable { case none, ten, fivePlusThree }

struct PlaySetupSheet: View {
    @Binding var elo: Int
    @Binding var colour: ColourChoice
    @Binding var time: TimeChoice
    @Binding var hints: Bool
    var onStart: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(String(elo))
                                .font(Theme.Font.numberXL)
                                .foregroundStyle(Theme.accent)
                                .contentTransition(.numericText(value: Double(elo)))
                            Text(Bot.describe(elo)).font(Theme.Font.headline).foregroundStyle(Theme.inkSoft)
                        }
                        Slider(value: Binding(get: { Double(elo) },
                                              set: { elo = Int(($0 / 50).rounded()) * 50 }),
                               in: Double(Bot.minElo)...Double(Bot.maxElo), step: 50) {
                            Text("Bot strength")
                        } onEditingChanged: { _ in Haptics.pickUp() }
                            .tint(Theme.accent)
                        HStack {
                            Text(String(Bot.minElo)); Spacer(); Text(String(Bot.maxElo))
                        }
                        .font(Theme.Font.caption.monospacedDigit())
                        .foregroundStyle(Theme.inkFaint)
                    }
                    .card(padding: Theme.Space.l)

                    group("Play as") {
                        SegmentedControl(options: [("White", ColourChoice.white), ("Random", .random), ("Black", .black)],
                                         selection: $colour)
                    }
                    group("Clock") {
                        SegmentedControl(options: [("No clock", TimeChoice.none), ("10 min", .ten), ("5 + 3", .fivePlusThree)],
                                         selection: $time)
                    }
                    Toggle(isOn: $hints) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Allow hints").font(Theme.Font.headline).foregroundStyle(Theme.ink)
                            Text("Hints make the game unrated.").captionStyle()
                        }
                    }
                    .tint(Theme.accent)
                    .card()
                }
                .padding(Theme.Space.margin)
            }
            .background(Theme.ground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                PrimaryButton("Start game") { dismiss(); onStart() }
                    .padding(.horizontal, Theme.Space.margin)
                    .padding(.bottom, Theme.Space.xs)
                    .background(Theme.ground)
            }
            .navigationTitle("New game")
            .inlineNavTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .presentationDetents([.large])
    }

    private func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title).captionStyle().padding(.horizontal, 4)
            content()
        }
    }
}

// MARK: - Game

struct PlayerStrip: View {
    var name: String
    var detail: String
    var side: Side
    var clock: String?
    var clockActive = false
    /// Captured pieces shown as small glyphs.
    var captured: [PieceKind] = []

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(side == .white ? Theme.evalWhite : Theme.evalBlack)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.hairline, lineWidth: side == .white ? 1 : 0))
                PieceImage(kind: .knight, side: side).padding(5)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(Theme.Font.headline).foregroundStyle(Theme.ink)
                HStack(spacing: 6) {
                    Text(detail).captionStyle()
                    HStack(spacing: -4) {
                        ForEach(Array(captured.enumerated()), id: \.offset) { _, k in
                            PieceImage(kind: k, side: side.opposite).frame(width: 14, height: 14)
                        }
                    }
                }
            }
            Spacer()
            if let clock {
                Text(clock)
                    .font(.system(.title3, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(clockActive ? Theme.ground : Theme.inkSoft)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(clockActive ? Theme.ink : Theme.surfaceSunk, in: .rect(cornerRadius: 10, style: .continuous))
                    .contentTransition(.numericText())
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Horizontal move chips; scrolls to the latest.
struct MoveStrip: View {
    var sans: [String]
    var current: Int?          // index into sans; nil = latest

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(Array(sans.enumerated()), id: \.offset) { i, san in
                        let on = i == (current ?? sans.count - 1)
                        Text(i % 2 == 0 ? "\(i / 2 + 1). \(san)" : san)
                            .font(Theme.Font.moveText)
                            .foregroundStyle(on ? Theme.ink : Theme.inkSoft)
                            .padding(.horizontal, 9).padding(.vertical, 6)
                            .background(on ? Theme.accentSoft : .clear, in: .rect(cornerRadius: 9))
                            .id(i)
                    }
                }
                .padding(.horizontal, Theme.Space.margin)
            }
            .onChange(of: sans.count) { _, n in
                withAnimation(Theme.Motion.fade) { proxy.scrollTo(n - 1, anchor: .trailing) }
            }
        }
        .frame(height: 36)
    }
}

/// Game layout. Pass in the board (BoardView) so the builder keeps move logic.
struct GameScreen<Board: View>: View {
    var opponent: PlayerStrip
    var you: PlayerStrip
    var sans: [String]
    var hintsAllowed: Bool
    /// Eval while hints are on; nil hides the bar (rated games).
    var eval: Score?
    var flipped = false
    @ViewBuilder var board: Board
    var onResign: () -> Void
    var onDraw: () -> Void
    var onHint: () -> Void
    var onFlip: () -> Void

    var body: some View {
        VStack(spacing: Theme.Space.s) {
            opponent.padding(.horizontal, Theme.Space.margin)
            HStack(spacing: Theme.Space.xs) {
                if let eval {
                    EvalBar(score: Double(eval.cp ?? 0) / 100, mate: eval.mate, flipped: flipped)
                }
                board
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, eval == nil ? Theme.Space.margin : Theme.Space.margin - 4)
            you.padding(.horizontal, Theme.Space.margin)
            MoveStrip(sans: sans, current: nil)
            Spacer(minLength: 0)
            HStack {
                toolbarButton("Resign", "flag", action: onResign)
                toolbarButton("Draw", "equal", action: onDraw)
                toolbarButton("Hint", "lightbulb", action: onHint).disabled(!hintsAllowed).opacity(hintsAllowed ? 1 : 0.35)
                toolbarButton("Flip", "arrow.up.arrow.down", action: onFlip)
            }
            .padding(.bottom, Theme.Space.xs)
        }
        .padding(.top, Theme.Space.xs)
        .background(Theme.ground.ignoresSafeArea())
        .inlineNavTitle()
    }

    private func toolbarButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 20, weight: .regular))
                Text(title).font(.caption2.weight(.medium))
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Game-over sheet.
struct GameOverSheet: View {
    var title: String              // "You won", "Checkmate. Level 6 wins", "Draw by repetition"
    var detail: String?
    var ratingDelta: Int?
    var onReview: () -> Void
    var onRematch: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(Theme.Font.title).foregroundStyle(Theme.ink)
                Spacer()
                if let d = ratingDelta {
                    Text(d >= 0 ? "+\(d)" : "\(d)")
                        .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                        .foregroundStyle(d >= 0 ? Theme.win : Theme.loss)
                }
            }
            if let detail { Text(detail).font(Theme.Font.callout).foregroundStyle(Theme.inkSoft) }
            PrimaryButton("Review game", action: onReview)
            Button("Rematch", action: onRematch).buttonStyle(.secondary)
        }
        .padding(Theme.Space.l)
        .padding(.top, Theme.Space.xs)
        .background(Theme.ground.ignoresSafeArea())
        .presentationDetents([.height(260)])
        .presentationCornerRadius(28)
    }
}

// MARK: - Puzzles

struct PuzzleScreen<Board: View>: View {
    var rating: Int
    var lastDelta: Int?
    var themes: [String]
    @Binding var theme: String
    var prompt: String             // "White to move. Find the best move."
    /// Last attempts, oldest first: true = solved.
    var recent: [Bool]
    /// nil while solving; set when the puzzle ends.
    var result: (solved: Bool, delta: Int)?
    @ViewBuilder var board: Board
    var onHint: () -> Void
    var onSkip: () -> Void
    var onNext: () -> Void
    var onRetry: () -> Void
    var onSolution: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
                    Text(String(rating))
                        .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(Theme.accent)
                        .contentTransition(.numericText(value: Double(rating)))
                    if let d = lastDelta, d != 0 {
                        Text(d > 0 ? "+\(d)" : "\(d)")
                            .font(.system(.headline, design: .rounded).monospacedDigit())
                            .foregroundStyle(d > 0 ? Theme.win : Theme.loss)
                    }
                    Spacer()
                    RecentDots(recent: recent)
                }
                .padding(.horizontal, Theme.Space.margin)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Theme.Space.xs) {
                        ForEach(themes, id: \.self) { t in
                            Button {
                                theme = t
                                Haptics.pickUp()
                            } label: {
                                Text(t)
                                    .font(Theme.Font.callout.weight(.medium))
                                    .foregroundStyle(t == theme ? Theme.ground : Theme.ink)
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 36)
                                    .background(t == theme ? Theme.ink : Theme.surface, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(t == theme ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, Theme.Space.margin)
                }

                board.padding(.horizontal, Theme.Space.margin)

                if let result {
                    PuzzleResultCard(solved: result.solved, ratingDelta: result.delta,
                                     onNext: onNext, onRetry: onRetry, onSolution: onSolution)
                        .padding(.horizontal, Theme.Space.margin)
                } else {
                    HStack {
                        Text(prompt).font(Theme.Font.headline).foregroundStyle(Theme.ink)
                        Spacer()
                        Button(action: onHint) { Image(systemName: "lightbulb") }
                            .frame(width: 44, height: 44)
                            .accessibilityLabel("Hint")
                        Button("Skip", action: onSkip)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, Theme.Space.margin)
                }
            }
            .padding(.vertical, Theme.Space.xs)
            .animation(Theme.Motion.card, value: result?.solved)
        }
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("Puzzles")
    }
}

struct RecentDots: View {
    var recent: [Bool]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(recent.suffix(10).enumerated()), id: \.offset) { _, ok in
                Circle().fill(ok ? Theme.win : Theme.loss).frame(width: 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(recent.suffix(10).filter { $0 }.count) of last \(min(recent.count, 10)) solved")
    }
}

// MARK: - My blunders

struct BlundersScreen: View {
    var items: [BlunderItem]
    var onOpen: (BlunderItem) -> Void

    var body: some View {
        List {
            let open = items.filter { !$0.fixed }, fixed = items.filter(\.fixed)
            if items.isEmpty {
                ContentUnavailableView("No blunders yet", systemImage: "checkmark.seal",
                                       description: Text("Review a game and your blunders land here to fix."))
                    .listRowBackground(Color.clear)
            }
            if !open.isEmpty { Section("To fix") { ForEach(open) { row($0) } } }
            if !fixed.isEmpty { Section("Fixed") { ForEach(fixed) { row($0) } } }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("Your blunders")
    }

    private func row(_ item: BlunderItem) -> some View {
        Button { onOpen(item) } label: {
            HStack(spacing: Theme.Space.s) {
                BoardView(pieces: Rules(fen: item.fen)?.pieces ?? [],
                          orientation: Rules(fen: item.fen)?.sideToMove ?? .white,
                          showCoordinates: false, interactive: false)
                    .frame(width: 56, height: 56)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.moveLabel).font(Theme.Font.headline).foregroundStyle(Theme.ink)
                    Text(item.fixed ? "Fixed" : "Find the move you missed").captionStyle()
                }
                Spacer()
                ClassificationBadge(kind: item.fixed ? .best : item.kind, size: 22)
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Theme.surface)
    }
}

// MARK: - History

struct HistoryScreen: View {
    var games: [GameSummary]
    var onOpen: (GameSummary) -> Void
    var onDelete: (GameSummary) -> Void
    var onImport: () -> Void

    var body: some View {
        List {
            if games.isEmpty {
                ContentUnavailableView("No games yet", systemImage: "clock",
                                       description: Text("Play a bot or paste a PGN to see games here."))
                    .listRowBackground(Color.clear)
            }
            ForEach(grouped, id: \.0) { day, list in
                Section(day) {
                    ForEach(list) { g in
                        Button { onOpen(g) } label: { row(g) }
                            .listRowBackground(Theme.surface)
                            .swipeActions { Button("Delete", role: .destructive) { onDelete(g) } }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("History")
        .toolbar {
            ToolbarItem(placement: .trailingBar) {
                Button(action: onImport) { Image(systemName: "plus") }
                    .accessibilityLabel("Import PGN")
            }
        }
    }

    private var grouped: [(String, [GameSummary])] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: games.sorted { $0.date > $1.date }) { cal.startOfDay(for: $0.date) }
        return groups.keys.sorted(by: >).map { day in
            let label = cal.isDateInToday(day) ? "Today"
                : cal.isDateInYesterday(day) ? "Yesterday"
                : day.formatted(.dateTime.weekday(.wide).day().month())
            return (label, groups[day]!)
        }
    }

    private func row(_ g: GameSummary) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(g.resultWord).font(Theme.Font.headline).foregroundStyle(g.resultColor)
                Text("\(g.moves) moves" + (g.opening.map { ", \($0)" } ?? "")).captionStyle().lineLimit(1)
            }
            Spacer()
            if let a = g.accuracy {
                Text(String(format: "%.1f", a))
                    .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.ink)
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.inkFaint)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - PGN import (sheet)

struct PGNImportSheet: View {
    @Binding var text: String
    /// Plain-English parse error with the line, e.g. "Line 12: Nf9 isn't a legal move."
    var error: String?
    var onReview: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $text)
                        .font(.system(.callout, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(Theme.Space.s)
                    if text.isEmpty {
                        Text("Paste a PGN")
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(Theme.inkFaint)
                            .padding(Theme.Space.s + 5)
                            .padding(.top, 3)
                            .allowsHitTesting(false)
                    }
                }
                .background(Theme.surfaceSunk, in: .rect(cornerRadius: Theme.Radius.button, style: .continuous))
                if let error {
                    Label(error, systemImage: "exclamationmark.circle")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.loss)
                }
                #if canImport(UIKit)
                Button {
                    if let s = UIPasteboard.general.string { text = s }
                } label: { Label("Paste", systemImage: "doc.on.clipboard") }
                    .buttonStyle(.secondary)
                #endif
                PrimaryButton("Review this game", action: onReview)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(Theme.Space.margin)
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle("Import PGN")
            .inlineNavTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}

// MARK: - About

struct AboutScreen: View {
    var version: String

    var body: some View {
        List {
            Section {
                Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Endgame")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .kerning(-1)
                    .foregroundStyle(Theme.accent)
                    .padding(.vertical, Theme.Space.xs)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text("Free, no accounts, works offline.").font(Theme.Font.headline)
                    Text("Nothing leaves your phone. Games, ratings and puzzles are stored on this device only.")
                        .font(Theme.Font.callout).foregroundStyle(Theme.inkSoft)
                }
                .padding(.vertical, 4)
                StatRow(label: "Version", value: version)
            }
            .listRowBackground(Theme.surface)
            Section("Credits") {
                credit("Stockfish", "Chess engine, GPLv3", "https://github.com/official-stockfish/Stockfish")
                credit("Lichess puzzle database", "CC0", "https://database.lichess.org/#puzzles")
                credit("cburnett pieces", "Colin M.L. Burnett, GPLv2+", "https://github.com/lichess-org/lila/tree/master/public/piece/cburnett")
                credit("ChessKit", "MIT", "https://github.com/chesskit-app/chesskit-swift")
            }
            .listRowBackground(Theme.surface)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("About")
    }

    private func credit(_ name: String, _ detail: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(Theme.Font.body).foregroundStyle(Theme.ink)
                    Text(detail).captionStyle()
                }
                Spacer()
                Image(systemName: "arrow.up.right").font(.footnote).foregroundStyle(Theme.inkFaint)
            }
        }
    }
}

// MARK: - Tab bar shell

/// Root: 4 tabs, tinted with the accent. Builder passes its real screens in.
struct RootTabs<Home: View, Play: View, Puzzles: View, History: View>: View {
    @ViewBuilder var home: Home
    @ViewBuilder var play: Play
    @ViewBuilder var puzzles: Puzzles
    @ViewBuilder var history: History

    var body: some View {
        TabView {
            NavigationStack { home }.tabItem { Label("Home", systemImage: "house") }
            NavigationStack { play }.tabItem { Label("Play", systemImage: "checkerboard.rectangle") }
            NavigationStack { puzzles }.tabItem { Label("Puzzles", systemImage: "puzzlepiece") }
            NavigationStack { history }.tabItem { Label("History", systemImage: "clock") }
        }
        .tint(Theme.accent)
    }
}
