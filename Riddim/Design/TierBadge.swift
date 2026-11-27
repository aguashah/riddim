import SwiftUI
import RiddimCore

/// Shield-shaped rank badge. Gets fancier with each tier:
/// flat → gradient + rim → wings + metallic rim + glow → rotating rays + shine sweep → aurora ring + sparkles.
struct TierBadge: View {
    let rank: Rank
    var size: CGFloat = 120
    var animated = true

    private var theme: TierTheme { TierTheme.for(rank.tier) }
    @State private var spin = false
    @State private var shine = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            if theme.flair >= 3 { rays }
            if theme.flair >= 2 { wings }
            if theme.flair >= 2 {
                Shield().fill(theme.primary.opacity(0.55)).blur(radius: size * 0.12)
                    .frame(width: size * 0.82, height: size)
                    .scaleEffect(pulse ? 1.08 : 0.96)
            }
            shield
            if theme.flair >= 4 { sparkles }
        }
        .frame(width: size * 1.5, height: size * 1.25)
        .onAppear {
            guard animated else { return }
            withAnimation(.linear(duration: theme.flair >= 4 ? 6 : 14).repeatForever(autoreverses: false)) { spin = true }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: false).delay(0.6)) { shine = true }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement()
        .accessibilityLabel(rank.title)
    }

    // MARK: Layers

    private var shield: some View {
        let w = size * 0.8, h = size
        return ZStack {
            // Lip, like the chunky buttons.
            Shield().fill(theme.dark).offset(y: size * 0.04)
            Shield().fill(LinearGradient(colors: theme.gradient, startPoint: .top, endPoint: .bottom))
            if theme.flair >= 1 {
                // Inner bevel.
                Shield().fill(.white.opacity(0.16)).scaleEffect(x: 0.8, y: 0.45, anchor: .top).offset(y: size * 0.08)
                    .mask(Shield())
            }
            if theme.flair >= 3 {
                // Shine sweep.
                Rectangle()
                    .fill(LinearGradient(colors: [.clear, .white.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing))
                    .frame(width: w * 0.35)
                    .rotationEffect(.degrees(20))
                    .offset(x: shine ? w : -w)
                    .mask(Shield())
            }
            rim
            VStack(spacing: size * 0.02) {
                if let emoji = theme.emoji {
                    Text(emoji).font(.system(size: size * 0.36))
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 2)
                } else {
                    Image(systemName: theme.symbol)
                        .font(.system(size: size * 0.34, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 2)
                }
                if rank.tier.hasDivisions { pips }
            }
            .offset(y: -size * 0.03)
        }
        .frame(width: w, height: h)
    }

    @ViewBuilder private var rim: some View {
        switch theme.flair {
        case 0:
            Shield().strokeBorderCompat(.white.opacity(0.18), lineWidth: size * 0.025)
        case 1:
            Shield().strokeBorderCompat(theme.light.opacity(0.9), lineWidth: size * 0.035)
        case 2, 3:
            Shield().strokeBorderCompat(
                AngularGradient(colors: [.white, theme.light, theme.dark, theme.light, .white], center: .center),
                lineWidth: size * 0.05)
        default:
            Shield().strokeBorderCompat(
                AngularGradient(colors: TierTheme.aurora, center: .center, angle: .degrees(spin ? 360 : 0)),
                lineWidth: size * 0.06)
                .shadow(color: .white.opacity(0.6), radius: size * 0.05)
        }
    }

    private var pips: some View {
        HStack(spacing: size * 0.035) {
            ForEach(1...3, id: \.self) { i in
                Image(systemName: "chevron.up")
                    .font(.system(size: size * 0.1, weight: .black))
                    .foregroundStyle(i <= rank.division ? Color.white : Color.white.opacity(0.25))
            }
        }
    }

    private var wings: some View {
        HStack(spacing: size * 0.55) {
            Wing().fill(LinearGradient(colors: [theme.light, theme.dark], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.38, height: size * 0.5)
                .scaleEffect(x: -1)
            Wing().fill(LinearGradient(colors: [theme.light, theme.dark], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.38, height: size * 0.5)
        }
        .offset(y: -size * 0.06)
        .opacity(0.95)
    }

    private var rays: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { i in
                Capsule()
                    .fill(LinearGradient(colors: [theme.light.opacity(0.7), .clear], startPoint: .bottom, endPoint: .top))
                    .frame(width: size * 0.06, height: size * 0.62)
                    .offset(y: -size * 0.36)
                    .rotationEffect(.degrees(Double(i) * 30))
            }
        }
        .rotationEffect(.degrees(spin ? 360 : 0))
    }

    private var sparkles: some View {
        ZStack {
            ForEach(0..<6, id: \.self) { i in
                Image(systemName: "sparkle")
                    .font(.system(size: size * (i % 2 == 0 ? 0.13 : 0.09), weight: .heavy))
                    .foregroundStyle(TierTheme.aurora[i % 4])
                    .offset(y: -size * 0.62)
                    .rotationEffect(.degrees(Double(i) * 60 + (spin ? 360 : 0)))
                    .opacity(pulse ? 1 : 0.5)
            }
        }
    }
}

/// Classic shield: flat top with rounded corners, curving to a point.
struct Shield: InsettableShape {
    var inset: CGFloat = 0

    func path(in r: CGRect) -> Path {
        let r = r.insetBy(dx: inset, dy: inset)
        let c = min(r.width, r.height) * 0.12
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + c), control: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.45))
        p.addCurve(to: CGPoint(x: r.midX, y: r.maxY),
                   control1: CGPoint(x: r.maxX, y: r.minY + r.height * 0.75),
                   control2: CGPoint(x: r.midX + r.width * 0.2, y: r.maxY - r.height * 0.06))
        p.addCurve(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.45),
                   control1: CGPoint(x: r.midX - r.width * 0.2, y: r.maxY - r.height * 0.06),
                   control2: CGPoint(x: r.minX, y: r.minY + r.height * 0.75))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.addQuadCurve(to: CGPoint(x: r.minX + c, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> Shield { var s = self; s.inset += amount; return s }
}

/// A three-ray fin pointing right.
struct Wing: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.2))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.05))
        p.addQuadCurve(to: CGPoint(x: r.maxX * 0.82, y: r.minY + r.height * 0.32), control: CGPoint(x: r.maxX * 0.98, y: r.minY + r.height * 0.22))
        p.addQuadCurve(to: CGPoint(x: r.maxX * 0.9, y: r.minY + r.height * 0.45), control: CGPoint(x: r.maxX * 0.95, y: r.minY + r.height * 0.36))
        p.addQuadCurve(to: CGPoint(x: r.maxX * 0.62, y: r.minY + r.height * 0.68), control: CGPoint(x: r.maxX * 0.84, y: r.minY + r.height * 0.62))
        p.addQuadCurve(to: CGPoint(x: r.maxX * 0.7, y: r.minY + r.height * 0.82), control: CGPoint(x: r.maxX * 0.72, y: r.minY + r.height * 0.74))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY * 0.75), control: CGPoint(x: r.midX * 0.6, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

extension InsettableShape {
    /// strokeBorder that accepts any ShapeStyle.
    func strokeBorderCompat<S: ShapeStyle>(_ style: S, lineWidth: CGFloat) -> some View {
        strokeBorder(style, lineWidth: lineWidth)
    }
}

/// Small inline badge + title for bars and rows.
struct RankChip: View {
    let rank: Rank

    var body: some View {
        HStack(spacing: 4) {
            TierBadge(rank: rank, size: 22, animated: false)
                .frame(width: 26, height: 26)
            Text(rank.title).font(.rd(12, .heavy)).textCase(.uppercase).tracking(0.4)
                .foregroundStyle(rank.tier == .legend
                                 ? AnyShapeStyle(LinearGradient(colors: TierTheme.aurora, startPoint: .leading, endPoint: .trailing))
                                 : AnyShapeStyle(TierTheme.for(rank.tier).light))
                .lineLimit(1)
        }
    }
}
