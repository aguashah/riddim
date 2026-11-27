import SwiftUI

// MARK: - Chunky 3D button

enum ChunkyKind {
    case primary, secondary, gold, danger

    var face: Color {
        switch self {
        case .primary: .rdAccent
        case .secondary: .rdCard
        case .gold: .rdGold
        case .danger: .rdRed
        }
    }
    var lip: Color {
        switch self {
        case .primary: .rdAccentDark
        case .secondary: .rdStroke
        case .gold: .rdGoldDark
        case .danger: .rdRedDark
        }
    }
    var text: Color {
        switch self {
        case .gold: .black
        case .secondary: .rdAccentLight
        default: .white
        }
    }
}

struct ChunkyButtonStyle: ButtonStyle {
    var kind: ChunkyKind = .primary
    var height: CGFloat = 56
    var fullWidth = true

    func makeBody(configuration: Configuration) -> some View {
        ChunkyBody(configuration: configuration, kind: kind, height: height, fullWidth: fullWidth)
    }

    private struct ChunkyBody: View {
        let configuration: Configuration
        let kind: ChunkyKind
        let height: CGFloat
        let fullWidth: Bool
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let pressed = configuration.isPressed && enabled
            let face = enabled ? kind.face : Color.rdCardRaised
            let lip = enabled ? kind.lip : Color.rdStroke
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(lip)
                    .offset(y: Metrics.lip)
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(face)
                    .overlay {
                        if kind == .secondary {
                            RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.rdStroke, lineWidth: 2)
                        }
                    }
                    .offset(y: pressed ? Metrics.lip : 0)
                configuration.label
                    .font(.rd(17, .heavy))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(enabled ? kind.text : Color.rdTextFaint)
                    .padding(.horizontal, 22)
                    .offset(y: pressed ? Metrics.lip : 0)
            }
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: height)
            .fixedSize(horizontal: !fullWidth, vertical: false)
            .padding(.bottom, Metrics.lip)
            .contentShape(Rectangle())
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
            .onChange(of: pressed) { _, now in if now { Haptics.tap(); SFX.play(.tap) } }
        }
    }
}

extension ButtonStyle where Self == ChunkyButtonStyle {
    static var chunky: ChunkyButtonStyle { ChunkyButtonStyle() }
    static func chunky(_ kind: ChunkyKind, height: CGFloat = 56, fullWidth: Bool = true) -> ChunkyButtonStyle {
        ChunkyButtonStyle(kind: kind, height: height, fullWidth: fullWidth)
    }
}

// MARK: - Cards & bits

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    var fill: Color = .rdCard
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                    .fill(fill)
                    .overlay(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                        .strokeBorder(Color.rdStroke, lineWidth: 1.5))
            )
    }
}

struct Pill: View {
    let text: String
    var icon: String?
    var color: Color = .rdAccentLight
    var body: some View {
        HStack(spacing: 5) {
            if let icon { Image(systemName: icon).font(.rd(12, .heavy)) }
            Text(text).font(.rd(12, .heavy)).textCase(.uppercase).tracking(0.5)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(color.opacity(0.14)))
    }
}

struct StatBadge: View {
    let icon: String
    let value: String
    let color: Color
    var unit: String? = nil
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.rd(18, .heavy)).foregroundStyle(color)
                .symbolRenderingMode(.hierarchical)
            Text(value).font(.rd(18, .heavy)).foregroundStyle(color).contentTransition(.numericText())
            if let unit { Text(unit).font(.rd(12, .heavy)).foregroundStyle(color.opacity(0.7)) }
        }
    }
}

struct ChunkyProgressBar: View {
    var value: Double
    var color: Color = .rdAccent
    var height: CGFloat = 16

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.rdCardRaised)
                Capsule().fill(color)
                    .frame(width: max(height, geo.size.width * min(max(value, 0), 1)))
                    .overlay(alignment: .top) {
                        Capsule().fill(.white.opacity(0.28)).frame(height: height * 0.28)
                            .padding(.horizontal, height * 0.5).padding(.top, height * 0.18)
                    }
                    .opacity(value <= 0 ? 0 : 1)
            }
        }
        .frame(height: height)
        .animation(.spring(response: 0.45, dampingFraction: 0.7), value: value)
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.rd(13, .heavy)).textCase(.uppercase).tracking(1.2)
            .foregroundStyle(Color.rdTextDim)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Big round icon tile used on intro screens.
struct HeroIcon: View {
    let symbol: String
    var color: Color = .rdAccent
    var size: CGFloat = 120
    @State private var bob = false

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.15)).frame(width: size * 1.35, height: size * 1.35)
            Circle().fill(color).frame(width: size, height: size)
                .overlay(Circle().fill(.white.opacity(0.18)).frame(width: size * 0.7).offset(x: -size * 0.1, y: -size * 0.2).blur(radius: 8))
            Image(systemName: symbol).font(.system(size: size * 0.45, weight: .heavy, design: .rounded)).foregroundStyle(.white)
        }
        .offset(y: bob ? -6 : 6)
        .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: bob)
        .onAppear { bob = true }
    }
}

extension View {
    func screenBackground() -> some View {
        background(Color.rdBackground.ignoresSafeArea())
    }
}

// MARK: - Entry animation

/// Fades and floats content up into place when it appears. Stagger with `delay`.
/// With Reduce Motion on it only fades.
struct Rise: ViewModifier {
    let delay: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 18)
            .scaleEffect(shown || reduceMotion ? 1 : 0.97)
            .onAppear {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.82).delay(delay)) { shown = true }
            }
    }
}

extension View {
    func rise(_ delay: Double = 0) -> some View { modifier(Rise(delay: delay)) }
    /// Stagger helper: the i-th item in a list, capped so long lists don't wait forever.
    func rise(index i: Int, step: Double = 0.05, base: Double = 0) -> some View { rise(base + min(Double(i), 8) * step) }
}
