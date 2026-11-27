import SwiftUI

/// Lightweight confetti burst drawn in a Canvas. Runs once from `start`.
struct ConfettiView: View {
    var count = 140
    var duration: Double = 3.2
    @State private var start = Date()
    @State private var particles: [Particle] = []

    struct Particle {
        let x: Double, vx: Double, vy: Double, spin: Double, size: Double, color: Color, shape: Int, delay: Double
    }

    static let colors: [Color] = [.rdAccent, .rdAccentLight, .rdGold, .white, .rdAccent, .rdOrange]

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSince(start)
                for p in particles {
                    let lt = t - p.delay
                    guard lt > 0, lt < duration else { continue }
                    let x = p.x * size.width + p.vx * lt
                    let y = -20 + p.vy * lt + 0.5 * 900 * lt * lt * 0.35
                    guard y < size.height + 40 else { continue }
                    let fade = max(0, min(1, (duration - lt) / 0.6))
                    var c = ctx
                    c.opacity = fade
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(p.spin * lt))
                    let rect = CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.shape == 0 ? p.size / 2 : p.size)
                    let path = p.shape == 2 ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: 2)
                    c.fill(path, with: .color(p.color))
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
        .onAppear {
            start = Date()
            particles = (0..<count).map { _ in
                Particle(x: .random(in: 0...1), vx: .random(in: -60...60), vy: .random(in: 60...260),
                         spin: .random(in: -8...8), size: .random(in: 7...13),
                         color: Self.colors.randomElement()!, shape: .random(in: 0...2), delay: .random(in: 0...0.5))
            }
        }
    }
}
