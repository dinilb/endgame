// Theme.swift: design tokens and small components for chess coach.
// Drop-in, no dependencies. iOS 17+. Spec: design/DESIGN.md.

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Colour

extension Color {
    /// Hex like 0x5847D6, with optional opacity.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    /// Adaptive light/dark colour.
    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        let dark_ = dark
        #if canImport(UIKit)
        return Color(UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
        #elseif canImport(AppKit)
        return Color(NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = dark ? dark_ : light
            return NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
        #else
        return Color(hex: light)
        #endif
    }
}

// MARK: - Cross-platform helpers (the app is iOS; macOS only for render checks)

extension View {
    /// Inline navigation title on iOS; no-op elsewhere.
    @ViewBuilder func inlineNavTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}

extension ToolbarItemPlacement {
    /// Top-right on iOS.
    static var trailingBar: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .automatic
        #endif
    }
}

enum Theme {
    // Surfaces
    static let ground      = Color.adaptive(0xE6E5E1, 0x141416)
    static let surface     = Color.adaptive(0xF2F1ED, 0x1E1E21)
    static let surfaceSunk = Color.adaptive(0xDCDBD6, 0x0E0E10)
    static let hairline    = Color.adaptive(0xCFCDC7, 0x2C2C30)

    // Text
    static let ink      = Color.adaptive(0x1B1A19, 0xEDECE8)
    static let inkSoft  = Color.adaptive(0x5E5C58, 0xA3A19C)
    static let inkFaint = Color.adaptive(0x8F8C86, 0x6C6A66)

    // Accent: always means "the best thing to do"
    static let accent     = Color.adaptive(0x5847D6, 0x8D80F2)
    static let accentSoft = accent.opacity(0.14)
    static let onAccent   = Color.adaptive(0xFFFFFF, 0x14121F)

    // Results
    static let win  = Color.adaptive(0x2F7D62, 0x5DBE97)
    static let loss = Color.adaptive(0xC2413A, 0xF07A70)

    // Eval (white / black advantage), same in both modes
    static let evalWhite = Color(hex: 0xF4F3EF)
    static let evalBlack = Color(hex: 0x2A2A2D)
    /// Eval graph's black side: softer grey on light so it isn't a heavy slab; the bar stays true black.
    static let graphBlack = Color.adaptive(0x55555B, 0x2A2A2D)

    enum Board {
        static let light      = Color(hex: 0xE3E4DF)   // chalk
        static let dark       = Color(hex: 0x7F8F96)   // slate
        static let lastMove   = Color(hex: 0x5847D6, opacity: 0.22)
        static let selected   = Color(hex: 0x5847D6, opacity: 0.38)
        static let legalMark  = Color(hex: 0x1B1A19, opacity: 0.22)
        static let check      = Color(hex: 0xC2413A, opacity: 0.55)
        static let arrowBest  = Color(hex: 0x5847D6, opacity: 0.85)
        static let arrowPlayed = Color(hex: 0x1B1A19, opacity: 0.35)
        static let arrowUser  = Color(hex: 0xD9792B, opacity: 0.80)
        static let radius: CGFloat = 10
        /// Arrow shaft width and head length as a fraction of square size.
        static let arrowShaft: CGFloat = 0.18
        static let arrowHead: CGFloat = 0.45
    }

    // MARK: Spacing / radius

    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 20
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 48
        static let margin: CGFloat = 20
    }

    enum Radius {
        static let board: CGFloat = 10
        static let card: CGFloat = 22
        static let button: CGFloat = 16
        static let bubble: CGFloat = 18
    }

    // MARK: Type (system, Dynamic Type relative)

    enum Font {
        static let hero     = SwiftUI.Font.system(size: 96, weight: .heavy, design: .rounded).monospacedDigit()
        static let numberXL = SwiftUI.Font.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit()
        static let title    = SwiftUI.Font.title2.weight(.semibold)
        static let headline = SwiftUI.Font.headline
        static let body     = SwiftUI.Font.body
        static let callout  = SwiftUI.Font.callout
        static let caption  = SwiftUI.Font.footnote.weight(.medium)
        static let moveText = SwiftUI.Font.subheadline.weight(.medium).monospacedDigit()
        static let badge    = SwiftUI.Font.system(.caption, design: .rounded).weight(.heavy)
    }

    // MARK: Motion

    enum Motion {
        static let piece = Animation.easeOut(duration: 0.18)
        static let fade  = Animation.easeOut(duration: 0.15)
        static let eval  = Animation.spring(response: 0.35, dampingFraction: 0.9)
        static let card  = Animation.spring(response: 0.3, dampingFraction: 0.92)
    }
}

// MARK: - Haptics

enum Haptics {
    #if canImport(UIKit)
    @MainActor static func pickUp() { UISelectionFeedbackGenerator().selectionChanged() }
    @MainActor static func drop() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    @MainActor static func capture() { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }
    @MainActor static func solved() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    @MainActor static func wrong() { UINotificationFeedbackGenerator().notificationOccurred(.error) }
    @MainActor static func blunder() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    #else
    static func pickUp() {}
    static func drop() {}
    static func capture() {}
    static func solved() {}
    static func wrong() {}
    static func blunder() {}
    #endif
}

// MARK: - Move classification
// In the app, CoachCore owns `MoveClass`; this file only adds the look.
// Standalone (no CoachCore), a local copy with the same cases keeps it compiling.

#if canImport(CoachCore)
import CoachCore
#else
enum MoveClass: String, CaseIterable, Sendable {
    case best, excellent, good, inaccuracy, mistake, blunder, missedWin
    var label: String {
        switch self {
        case .best: "Best"
        case .excellent: "Excellent"
        case .good: "Good"
        case .inaccuracy: "Inaccuracy"
        case .mistake: "Mistake"
        case .blunder: "Blunder"
        case .missedWin: "Missed win"
        }
    }
    var isError: Bool { [.inaccuracy, .mistake, .blunder, .missedWin].contains(self) }
}
#endif

extension MoveClass {
    var title: String { label }

    var color: Color {
        switch self {
        case .best: Theme.accent
        case .excellent: .adaptive(0x3B78C9, 0x6EA4EC)
        case .good: .adaptive(0x6F8A82, 0x93AFA6)
        case .inaccuracy: .adaptive(0xD98A2B, 0xEBA552)
        case .mistake: .adaptive(0xDB6235, 0xF08456)
        case .blunder: Theme.loss
        case .missedWin: .adaptive(0xA8457A, 0xE07FB0)
        }
    }

    /// SF Symbol name, or nil when the badge shows a chess glyph instead.
    var symbol: String? {
        switch self {
        case .best: "star.fill"
        case .good: "checkmark"
        case .missedWin: "arrow.uturn.down"
        default: nil
        }
    }

    /// Chess annotation shown inside the badge when there's no symbol.
    var badgeGlyph: String {
        switch self {
        case .excellent: "!"
        case .inaccuracy: "?!"
        case .mistake: "?"
        case .blunder: "??"
        default: ""
        }
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Font.headline)
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Theme.accent, in: .rect(cornerRadius: Theme.Radius.button, style: .continuous))
            .opacity(configuration.isPressed ? 0.9 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Theme.Motion.fade, value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Font.headline)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.surfaceSunk, in: .rect(cornerRadius: Theme.Radius.button, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(Theme.Motion.fade, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}
extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// Convenience: `PrimaryButton("Play a bot") { ... }`
struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .buttonStyle(.primary)
    }
}

// MARK: - Card

struct CardModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var padding: CGFloat = Theme.Space.m

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: Theme.Radius.card, style: .continuous))
            .overlay {
                if scheme == .dark {
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 1)
                }
            }
    }
}

extension View {
    /// Surface card: no shadow, hairline only in dark mode.
    func card(padding: CGFloat = Theme.Space.m) -> some View {
        modifier(CardModifier(padding: padding))
    }

    /// Screen background + side margins.
    func screen() -> some View {
        self
            .padding(.horizontal, Theme.Space.margin)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Theme.ground.ignoresSafeArea())
    }

    /// Sentence-case caption label.
    func captionStyle() -> some View {
        font(Theme.Font.caption).foregroundStyle(Theme.inkSoft)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { content.card() }
}

// MARK: - Segmented control (capsule)

struct SegmentedControl<Value: Hashable>: View {
    let options: [(label: String, value: Value)]
    @Binding var selection: Value
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button {
                    withAnimation(Theme.Motion.card) { selection = option.value }
                    Haptics.pickUp()
                } label: {
                    Text(option.label)
                        .font(Theme.Font.callout.weight(isOn ? .semibold : .regular))
                        .foregroundStyle(isOn ? Theme.ink : Theme.inkSoft)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if isOn {
                                Capsule().fill(Theme.surface)
                                    .matchedGeometryEffect(id: "pill", in: ns)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.surfaceSunk, in: Capsule())
    }
}

// MARK: - Classification badge

struct ClassificationBadge: View {
    let kind: MoveClass
    var size: CGFloat = 18

    var body: some View {
        ZStack {
            Circle().fill(kind.color)
            if let symbol = kind.symbol {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.5, weight: .bold))
            } else {
                Text(kind.badgeGlyph)
                    .font(.system(size: size * (kind.badgeGlyph.count > 1 ? 0.46 : 0.6), weight: .heavy, design: .rounded))
                    .kerning(-0.5)
            }
        }
        .foregroundStyle(.white)
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(kind.title)
    }
}

// MARK: - Eval bar

/// Vertical bar beside the board. `score` in pawns from White's view;
/// `mate` (non-nil) overrides it: positive = White mates.
struct EvalBar: View {
    var score: Double
    var mate: Int? = nil
    var flipped: Bool = false
    var width: CGFloat = 10

    private var whiteShare: Double {
        if let mate { return mate > 0 ? 1 : 0 }
        // Smooth curve: ±4 pawns ≈ 90/10.
        let s = 1 / (1 + exp(-0.55 * score))
        return min(max(s, 0.02), 0.98)
    }

    private var label: String {
        if let mate { return "M\(abs(mate))" }
        return String(format: "%.1f", abs(score))
    }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let whiteH = h * whiteShare
            ZStack(alignment: flipped ? .top : .bottom) {
                Rectangle().fill(Theme.evalBlack)
                Rectangle().fill(Theme.evalWhite).frame(height: whiteH)
            }
            .clipShape(.rect(cornerRadius: width / 2))
            .animation(Theme.Motion.eval, value: whiteShare)
        }
        .frame(width: width)
        .accessibilityElement()
        .accessibilityLabel("Evaluation")
        .accessibilityValue(mate != nil ? "mate in \(abs(mate!))" : String(format: "%+.1f", score))
    }

    /// Small score text, place next to the bar at the leading side's end.
    var scoreLabel: some View {
        Text(label)
            .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(Theme.inkSoft)
    }
}

// MARK: - Eval graph

struct EvalPoint: Identifiable, Hashable, Sendable {
    let ply: Int
    let score: Double          // pawns, White's view
    let kind: MoveClass?
    var id: Int { ply }
}

/// Signature review graph. Drag to scrub; `current` is the ply on the board.
struct EvalGraph: View {
    let points: [EvalPoint]
    @Binding var current: Int
    var height: CGFloat = 120
    var clamp: Double = 6

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let n = max(points.count - 1, 1)
            let x = { (i: Int) in w * CGFloat(i) / CGFloat(n) }
            let y = { (s: Double) in
                let c = min(max(s, -clamp), clamp)
                return h / 2 - CGFloat(c / clamp) * (h / 2)
            }
            let line = Path { p in
                for (i, pt) in points.enumerated() {
                    let pos = CGPoint(x: x(i), y: y(pt.score))
                    i == 0 ? p.move(to: pos) : p.addLine(to: pos)
                }
            }
            let area = Path { p in
                p.move(to: CGPoint(x: 0, y: h))
                for (i, pt) in points.enumerated() { p.addLine(to: CGPoint(x: x(i), y: y(pt.score))) }
                p.addLine(to: CGPoint(x: w, y: h))
                p.closeSubpath()
            }

            ZStack(alignment: .topLeading) {
                Rectangle().fill(Theme.graphBlack)
                area.fill(Theme.evalWhite)
                Path { p in p.move(to: CGPoint(x: 0, y: h / 2)); p.addLine(to: CGPoint(x: w, y: h / 2)) }
                    .stroke(Color.gray.opacity(0.5), lineWidth: 0.5)
                line.stroke(Theme.inkFaint, lineWidth: 1)

                ForEach(Array(points.enumerated()), id: \.element.id) { i, pt in
                    if let kind = pt.kind, kind.isError {
                        Circle().fill(kind.color)
                            .overlay(Circle().stroke(.white, lineWidth: 1))
                            .frame(width: 7, height: 7)
                            .position(x: x(i), y: y(pt.score))
                    }
                }

                Rectangle().fill(Theme.accent)
                    .frame(width: 1.5, height: h)
                    .offset(x: x(min(current, n)) - 0.75)
            }
            .clipShape(.rect(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                let i = Int((g.location.x / max(w, 1) * CGFloat(n)).rounded())
                let clamped = min(max(i, 0), points.count - 1)
                if clamped != current {
                    current = clamped
                    Haptics.pickUp()
                }
            })
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("Evaluation graph")
        .accessibilityValue("Move \(current / 2 + 1)")
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: current = min(current + 1, points.count - 1)
            case .decrement: current = max(current - 1, 0)
            @unknown default: break
            }
        }
    }
}

// MARK: - Coach line

struct CoachLine: View {
    let kind: MoveClass
    let move: String          // e.g. "23. Nxe5"
    let message: String       // plain English
    var bestLine: String? = nil
    var onShowBest: (() -> Void)? = nil
    /// Turn this move into a puzzle; shows a small Retry button in the header.
    var onRetry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(spacing: Theme.Space.xs) {
                ClassificationBadge(kind: kind, size: 26)
                Text(kind.title).font(Theme.Font.headline).foregroundStyle(kind.color)
                Text(move).font(Theme.Font.moveText).foregroundStyle(Theme.inkSoft).lineLimit(1)
                Spacer(minLength: 0)
                if let onRetry {
                    Button(action: onRetry) {
                        Label("Retry", systemImage: "arrow.counterclockwise")
                            .font(Theme.Font.caption.weight(.semibold))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 32)
                            .background(Theme.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Retry this move")
                }
            }
            Text(message)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let bestLine {
                HStack {
                    Text("Best: ").font(Theme.Font.caption).foregroundStyle(Theme.inkSoft)
                    + Text(bestLine).font(Theme.Font.moveText).foregroundStyle(Theme.accent)
                    Spacer()
                    if let onShowBest {
                        Button("Show", action: onShowBest)
                            .font(Theme.Font.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(minWidth: 44, minHeight: 32)
                    }
                }
            }
        }
        .padding(Theme.Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.accentSoft, in: .rect(cornerRadius: Theme.Radius.bubble, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Puzzle result

struct PuzzleResultCard: View {
    let solved: Bool
    let ratingDelta: Int
    var onNext: () -> Void
    var onRetry: (() -> Void)? = nil
    var onSolution: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: solved ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(solved ? Theme.win : Theme.loss)
                Text(solved ? "Solved" : "Not quite")
                    .font(Theme.Font.title)
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(ratingDelta >= 0 ? "+\(ratingDelta)" : "\(ratingDelta)")
                    .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(ratingDelta >= 0 ? Theme.win : Theme.loss)
            }
            if solved {
                Button("Next puzzle", action: onNext).buttonStyle(.primary)
            } else {
                HStack(spacing: Theme.Space.xs) {
                    if let onSolution { Button("Solution", action: onSolution).buttonStyle(.secondary) }
                    if let onRetry { Button("Retry", action: onRetry).buttonStyle(.secondary) }
                    Button("Next", action: onNext).buttonStyle(.primary)
                }
            }
        }
        .card(padding: Theme.Space.l)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

// MARK: - Stat row

struct StatRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack {
            Text(label).captionStyle()
            Spacer()
            Text(value)
                .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Preview

#Preview("Theme") {
    @Previewable @State var side = 1
    @Previewable @State var ply = 18
    let pts: [EvalPoint] = (0..<40).map { i in
        let s = sin(Double(i) / 5) * 2 + (i > 25 ? -3 : 0.3)
        let k: MoveClass? = i == 14 ? .inaccuracy : i == 26 ? .blunder : i == 31 ? .mistake : nil
        return EvalPoint(ply: i, score: s, kind: k)
    }
    return ScrollView {
        VStack(spacing: Theme.Space.m) {
            PrimaryButton("Play a bot") {}
            SegmentedControl(options: [("White", 0), ("Random", 1), ("Black", 2)], selection: $side)
            HStack { ForEach(MoveClass.allCases, id: \.self) { ClassificationBadge(kind: $0, size: 28) } }
            EvalGraph(points: pts, current: $ply)
            CoachLine(kind: .mistake, move: "23. Nxe5",
                      message: "This drops your knight. Nf3 kept it defended.",
                      bestLine: "Nf3 Qd7 O-O", onShowBest: {})
            HStack { EvalBar(score: 1.4).frame(height: 200); Spacer() }
            PuzzleResultCard(solved: true, ratingDelta: 8, onNext: {})
        }
        .padding(.top)
        .screen()
    }
    .background(Theme.ground)
}
