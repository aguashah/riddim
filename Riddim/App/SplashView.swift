import SwiftUI

/// Launch moment: a little drum fill rolls in, every hit sends a ring out across the dark,
/// the logo springs in on the big downbeat, then everything zooms away into the app.
struct SplashView: View {
    let onDone: () -> Void
    @State private var start = Date()
    @State private var showLogo = false
    @State private var showWord = false
    @State private var leaving = false

    /// Hit times of the fill in `SFX.splash`, with how big each ring gets.
    private let hits: [(Double, Double)] = [(0, 0.5), (0.11, 0.55), (0.22, 0.65), (0.33, 0.6), (0.44, 0.7), (0.55, 0.7),
                                            (0.66, 0.75), (0.72, 0.8), (0.88, 1.4)]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RadialGradient(colors: [Color.rdAccent.opacity(0.4), .clear], center: .center, startRadius: 0, endRadius: 480)
                .ignoresSafeArea()
                .opacity(showLogo ? 1 : 0)

            TimelineView(.animation) { tl in
                let t = tl.date.timeIntervalSince(start)
                Canvas { ctx, size in
                    let c = CGPoint(x: size.width / 2, y: size.height / 2 - 40)
                    for (i, h) in hits.enumerated() {
                        let lt = t - h.0
                        guard lt > 0, lt < 1.4 else { continue }
                        let r = 40 + lt * 420 * h.1
                        let alpha = max(0, 1 - lt / 1.4) * (i == hits.count - 1 ? 0.9 : 0.55)
                        let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                        ctx.stroke(Path(ellipseIn: rect), with: .color(Color.rdAccentLight.opacity(alpha)),
                                   lineWidth: i == hits.count - 1 ? 6 : 3)
                    }
                }
            }
            .ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    Circle().fill(Color.rdAccent.opacity(0.22)).frame(width: 190, height: 190)
                    Circle().fill(Color.rdAccentDark).frame(width: 132, height: 132).offset(y: 7)
                    Circle().fill(Color.rdAccent).frame(width: 132, height: 132)
                        .overlay(Circle().fill(.white.opacity(0.18)).frame(width: 80, height: 30).offset(x: -10, y: -38).blur(radius: 6))
                    Image(systemName: "waveform").font(.system(size: 56, weight: .heavy)).foregroundStyle(.white)
                }
                .scaleEffect(showLogo ? 1 : 0.1)
                .opacity(showLogo ? 1 : 0)

                VStack(spacing: 6) {
                    Text("Riddim").font(.rd(48, .heavy)).foregroundStyle(.white)
                    Text("feel it · tap it · keep it").font(.rd(15, .bold)).tracking(2).foregroundStyle(Color.rdAccentLight)
                }
                .opacity(showWord ? 1 : 0)
                .offset(y: showWord ? 0 : 14)
            }
        }
        .scaleEffect(leaving ? 1.25 : 1)
        .opacity(leaving ? 0 : 1)
        .task {
            start = Date()
            SFX.play(.splash)
            try? await Task.sleep(for: .milliseconds(880))
            Haptics.strong()
            withAnimation(.spring(response: 0.55, dampingFraction: 0.55)) { showLogo = true }
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.easeOut(duration: 0.5)) { showWord = true }
            try? await Task.sleep(for: .milliseconds(1150))
            SFX.play(.splashOut)
            withAnimation(.easeIn(duration: 0.5)) { leaving = true }
            try? await Task.sleep(for: .milliseconds(550))
            onDone()
        }
    }
}
