import Foundation

public enum Judgement: Int, Sendable, Comparable {
    case miss, ok, good, perfect

    public var credit: Double { [0, 0.5, 0.8, 1][rawValue] }
    public var word: String { ["Miss", "OK", "Good", "Perfect"][rawValue] }
    public static func < (a: Judgement, b: Judgement) -> Bool { a.rawValue < b.rawValue }

    public static func of(offset: Double, _ t: Tolerance) -> Judgement {
        let d = abs(offset)
        if d <= t.perfect { return .perfect }
        if d <= t.good { return .good }
        if d <= t.ok { return .ok }
        return .miss
    }
}

/// How one exercise went.
public struct TapReport: Sendable, Equatable {
    public var judgements: [Judgement]
    /// Signed offset per target (tap minus target, seconds). nil = missed. Negative = early.
    public var offsets: [Double?]
    /// Taps that matched nothing.
    public var extras: Int
    public var score: Int
    /// Average signed offset of hits. Negative = you play ahead of the beat.
    public var meanOffset: Double
    /// Average absolute offset of hits.
    public var meanError: Double
    /// Same, for the part you played on your own (nil if there was none).
    public var soloScore: Int?
    /// Tempo drift on your own, percent: + means you sped up (rushed), − slowed down (dragged). nil if not enough taps.
    public var drift: Double?

    public var hits: Int { offsets.compactMap { $0 }.count }
    public var perfects: Int { judgements.filter { $0 == .perfect }.count }
}

public enum TimingScorer {
    /// Extra taps cost a quarter of a hit each, so mashing doesn't pay.
    static let extraPenalty = 0.25

    /// Matches taps to targets (nearest unused target within the ok window) and scores the result.
    /// Taps well before the first target or after the last are ignored, so nothing punishes a slow start.
    public static func score(targets: [Target], taps: [Double], tolerance tol: Tolerance, minGap: Double) -> TapReport {
        let t = tol.clamped(minGap: minGap)
        guard !targets.isEmpty else {
            return TapReport(judgements: [], offsets: [], extras: 0, score: 0, meanOffset: 0, meanError: 0, soloScore: nil, drift: nil)
        }
        var offsets = [Double?](repeating: nil, count: targets.count)
        var extras = 0
        let first = targets.first!.time - t.ok * 2, last = targets.last!.time + t.ok * 2
        var cursor = 0
        for tap in taps.sorted() where tap >= first && tap <= last {
            while cursor < targets.count - 1 && targets[cursor].time + t.ok < tap { cursor += 1 }
            // Nearest free target around the cursor.
            var best: Int?
            var bestD = Double.infinity
            for i in max(0, cursor - 1)...min(targets.count - 1, cursor + 1) where offsets[i] == nil {
                let d = abs(tap - targets[i].time)
                if d <= t.ok && d < bestD { best = i; bestD = d }
            }
            if let b = best { offsets[b] = tap - targets[b].time } else { extras += 1 }
        }
        let judgements = offsets.map { $0.map { Judgement.of(offset: $0, t) } ?? .miss }
        let hitOffsets = offsets.compactMap { $0 }
        let score = Self.percent(judgements, extras: extras)

        let soloIdx = targets.indices.filter { targets[$0].solo }
        var soloScore: Int?
        var drift: Double?
        if !soloIdx.isEmpty {
            soloScore = Self.percent(soloIdx.map { judgements[$0] }, extras: 0)
            let pts = soloIdx.compactMap { i in offsets[i].map { (targets[i].time, $0) } }
            if pts.count >= 4 {
                // Slope of offset over time: taps drifting earlier and earlier = rushing.
                let mx = pts.map(\.0).reduce(0, +) / Double(pts.count)
                let my = pts.map(\.1).reduce(0, +) / Double(pts.count)
                let num = pts.map { ($0.0 - mx) * ($0.1 - my) }.reduce(0, +)
                let den = pts.map { ($0.0 - mx) * ($0.0 - mx) }.reduce(0, +)
                if den > 0 { drift = -num / den * 100 }
            }
        }
        return TapReport(judgements: judgements, offsets: offsets, extras: extras, score: score,
                         meanOffset: hitOffsets.isEmpty ? 0 : hitOffsets.reduce(0, +) / Double(hitOffsets.count),
                         meanError: hitOffsets.isEmpty ? 0 : hitOffsets.map(abs).reduce(0, +) / Double(hitOffsets.count),
                         soloScore: soloScore, drift: drift)
    }

    static func percent(_ j: [Judgement], extras: Int) -> Int {
        guard !j.isEmpty else { return 0 }
        let credit = j.map(\.credit).reduce(0, +) - Double(extras) * extraPenalty
        return Int((max(0, credit) / Double(j.count) * 100).rounded())
    }

    /// Median offset of a calibration run: what to subtract from every future tap.
    public static func calibration(targets: [Double], taps: [Double]) -> Double? {
        var offs: [Double] = []
        for tap in taps {
            guard let nearest = targets.min(by: { abs($0 - tap) < abs($1 - tap) }) else { continue }
            let d = tap - nearest
            if abs(d) < 0.25 { offs.append(d) }
        }
        guard offs.count >= 6 else { return nil }
        let s = offs.sorted()
        return s[s.count / 2]
    }

    /// Short human summary of a report ("A touch early", "You sped up 4%").
    public static func tendency(_ r: TapReport) -> String? {
        if let d = r.drift, abs(d) >= 2.5 {
            return d > 0 ? "You sped up about \(Int(d.rounded()))% on your own. Breathe and sit back." :
                "You slowed down about \(Int((-d).rounded()))% on your own. Keep the energy up."
        }
        guard r.hits >= 4 else { return nil }
        let ms = Int((r.meanOffset * 1000).rounded())
        if ms <= -25 { return "You're \(-ms) ms ahead of the beat on average. Relax into it." }
        if ms >= 25 { return "You're \(ms) ms behind the beat on average. Lean in a little." }
        return nil
    }
}
