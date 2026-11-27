import RiddimCore
import SwiftUI

/// A rhythm drawn as a necklace: one bead per step around a circle, the line you tap in bright beads on the outside,
/// the other parts on inner rings. Ticks mark the beat groups. With a `playhead` (seconds into the cycle) a hand sweeps
/// round and beads light up as they sound. Rhythms from every culture read the same way on a circle.
struct Necklace: View {
    let rhythm: Rhythm
    /// Steps of the line you tap.
    var line: [Int]? = nil
    var size: CGFloat = 260
    /// 0…1 position in the cycle, or nil when stopped.
    var phase: Double? = nil
    var muted: Set<Int> = []

    var body: some View {
        Canvas { ctx, sz in
            let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
            let n = rhythm.steps
            let outer = min(sz.width, sz.height) / 2 - 16
            let lineSteps = Set(line ?? rhythm.tapSteps)
            let current = phase.map { Int(($0 * Double(n)).rounded(.down)) % n }

            func point(_ step: Double, _ r: CGFloat) -> CGPoint {
                let a = step / Double(n) * 2 * .pi - .pi / 2
                return CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
            }

            // Ring.
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - outer, y: c.y - outer, width: outer * 2, height: outer * 2)),
                       with: .color(Color.rdStroke), lineWidth: 3)
            // Group ticks.
            for g in rhythm.groupStarts {
                var p = Path()
                p.move(to: point(Double(g), outer + 9)); p.addLine(to: point(Double(g), outer + 15))
                ctx.stroke(p, with: .color(g == 0 ? .white : Color.rdTextDim), style: StrokeStyle(lineWidth: g == 0 ? 4 : 3, lineCap: .round))
            }
            // Polygon joining the tap line's beads: each rhythm gets its own shape.
            if lineSteps.count >= 2 {
                var poly = Path()
                for (i, s) in lineSteps.sorted().enumerated() {
                    i == 0 ? poly.move(to: point(Double(s), outer)) : poly.addLine(to: point(Double(s), outer))
                }
                poly.closeSubpath()
                ctx.fill(poly, with: .color(Color.rdAccent.opacity(0.12)))
                ctx.stroke(poly, with: .color(Color.rdAccent.opacity(0.45)), lineWidth: 2)
            }
            // Inner rings: other tracks.
            let others = rhythm.tracks.indices.filter { !rhythm.tapTracks.contains($0) }.prefix(3)
            for (k, ti) in others.enumerated() {
                let r = outer * (0.72 - CGFloat(k) * 0.17)
                let dim = muted.contains(ti)
                for s in rhythm.tracks[ti].steps {
                    let p = point(Double(s), r)
                    let lit = s == current
                    let rr: CGFloat = lit ? 6 : 4.5
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - rr, y: p.y - rr, width: rr * 2, height: rr * 2)),
                             with: .color(dim ? Color.rdCardRaised : (lit ? .white : Color.rdAccentLight.opacity(0.55))))
                }
            }
            // Outer beads.
            for s in 0..<n {
                let p = point(Double(s), outer)
                let hit = lineSteps.contains(s)
                let lit = s == current
                let r: CGFloat = hit ? (lit ? 14 : 11) : 4
                let rect = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
                if hit { ctx.fill(Path(ellipseIn: rect.offsetBy(dx: 0, dy: 2.5)), with: .color(Color.rdAccentDark)) }
                ctx.fill(Path(ellipseIn: rect), with: .color(hit ? (lit ? .white : Color.rdAccent) : (lit ? .white : Color.rdTextFaint)))
            }
            // Hand.
            if let phase {
                let a = phase * 2 * .pi - .pi / 2
                var hand = Path()
                hand.move(to: c)
                hand.addLine(to: CGPoint(x: c.x + cos(a) * (outer - 20), y: c.y + sin(a) * (outer - 20)))
                ctx.stroke(hand, with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(.white))
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("\(rhythm.name): \(rhythm.counting)")
    }
}
