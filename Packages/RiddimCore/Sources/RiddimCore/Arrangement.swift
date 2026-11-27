import Foundation

/// What you tap in an exercise.
public enum TapLine: Sendable, Equatable {
    /// The rhythm's own tap line (its `tapTracks`).
    case rhythm
    /// Every beat.
    case beats
    /// The start of every beat group (2 + 2 + 3 …).
    case groups
    /// These tracks' hits.
    case tracks([Int])
    /// Exactly these steps (e.g. only the downbeat).
    case steps([Int])
}

/// What plays while you keep going on your own.
public enum SoloMode: Sendable, Equatable {
    /// The groove carries on; only the line you tap goes quiet.
    case muteTapLine
    /// Total silence. Your inner clock against the real one.
    case silent
    /// Only a quiet click on the beats.
    case clickOnly
}

/// How strict timing is. Windows in seconds either side of the target.
public struct Tolerance: Sendable, Equatable {
    public var perfect: Double
    public var good: Double
    public var ok: Double

    public static let starter = Tolerance(perfect: 0.06, good: 0.11, ok: 0.18)
    public static let normal = Tolerance(perfect: 0.045, good: 0.09, ok: 0.15)
    public static let strict = Tolerance(perfect: 0.035, good: 0.07, ok: 0.12)

    /// Never let windows overlap the next target: cap them at 45% of the shortest gap.
    public func clamped(minGap: Double) -> Tolerance {
        let cap = max(0.04, minGap * 0.45)
        guard ok > cap else { return self }
        let k = cap / ok
        return Tolerance(perfect: perfect * k, good: good * k, ok: cap)
    }
}

/// One tapping exercise: which rhythm, how fast, how long with help and how long on your own.
public struct TapSpec: Sendable, Equatable {
    public var rhythmID: String
    public var bpm: Int
    public var tap: TapLine
    /// Cycles where the full groove plays and you tap along.
    public var guideCycles: Int
    /// Cycles you carry on your own.
    public var soloCycles: Int
    public var solo: SoloMode
    /// Show the falling-dots lane while the guide plays.
    public var showLane: Bool
    /// Call and response: hear the line for one cycle, play it back the next.
    public var echo: Bool
    /// Add a quiet click on every beat while the guide plays.
    public var click: Bool
    public var tolerance: Tolerance

    public init(_ rhythmID: String, bpm: Int, tap: TapLine = .rhythm, guide: Int = 4, solo soloCycles: Int = 0,
                mode: SoloMode = .muteTapLine, lane: Bool = true, echo: Bool = false, click: Bool = false,
                tolerance: Tolerance = .normal) {
        self.rhythmID = rhythmID; self.bpm = bpm; self.tap = tap; guideCycles = guide; self.soloCycles = soloCycles
        solo = mode; showLane = lane; self.echo = echo; self.click = click; self.tolerance = tolerance
    }
}

/// One sound at an exact sample frame.
public struct Event: Sendable, Equatable {
    public let frame: Int
    public let instrument: Instrument
    public let velocity: Float
}

/// A moment you should tap.
public struct Target: Sendable, Equatable {
    public let time: Double
    /// Part of the "on your own" section.
    public let solo: Bool
    /// Drawn in the lane.
    public let visible: Bool
}

public struct Section: Sendable, Equatable {
    public enum Kind: Sendable, Equatable { case countIn, guide, solo, call, response, ending }
    public let kind: Kind
    public let start: Double
    public let end: Double
}

/// A finished timeline the audio engine plays sample by sample, plus everything the UI and scorer need to know about it.
public struct Arrangement: Sendable {
    public var events: [Event]
    public var length: Int
    public var sampleRate: Double
    public var loops: Bool
    public var targets: [Target]
    public var sections: [Section]
    public var cycleSeconds: Double
    public var stepSeconds: Double
    public var duration: Double { Double(length) / sampleRate }

    public func section(at t: Double) -> Section? { sections.first { t >= $0.start && t < $0.end } }

    /// Shortest gap between targets (for clamping the tolerance windows).
    public var minGap: Double {
        let times = targets.map(\.time)
        guard times.count > 1 else { return 1 }
        return zip(times.dropFirst(), times).map { $0 - $1 }.min() ?? 1
    }
}

public enum Arranger {
    /// Steps of `rhythm` you tap for `line`, and the tracks to silence when you play that line on your own.
    public static func line(_ line: TapLine, of r: Rhythm) -> (steps: [Int], tracks: [Int]) {
        switch line {
        case .rhythm: (r.tapSteps, r.tapTracks)
        case .beats: (Array(stride(from: 0, to: r.steps, by: r.stepsPerBeat)), [])
        case .groups: (r.groupStarts, [])
        case .tracks(let t): (Rhythm.steps(of: t, in: r.tracks), t)
        case .steps(let s): (s.filter { $0 < r.steps }, [])
        }
    }

    /// Count-in: one cycle of clicks on the beat groups if it's short, otherwise the last four beats.
    static func countIn(_ r: Rhythm, step: Double) -> (clicks: [(Double, Bool)], length: Double) {
        let cycle = Double(r.steps) * step
        if cycle <= 4.6 {
            return (r.groupStarts.enumerated().map { (Double($1) * step, $0 == 0) }, cycle)
        }
        let beat = step * Double(r.stepsPerBeat)
        return ((0..<4).map { (Double($0) * beat, $0 == 0) }, 4 * beat)
    }

    public static func exercise(_ spec: TapSpec, sampleRate sr: Double) -> Arrangement? {
        guard let r = Library.rhythm(spec.rhythmID) else { return nil }
        let step = r.stepSeconds(bpm: Double(spec.bpm))
        let cycle = Double(r.steps) * step
        let (tapSteps, tapTracks) = line(spec.tap, of: r)
        var hits: [(Double, Instrument, Float)] = []
        var targets: [Target] = []
        var sections: [Section] = []

        let count = countIn(r, step: step)
        for (t, accent) in count.clicks { hits.append((t, accent ? .clickAccent : .click, accent ? 1 : 0.8)) }
        sections.append(Section(kind: .countIn, start: 0, end: count.length))
        var t0 = count.length

        func beatClicks(at start: Double, volume: Float) {
            for (i, g) in r.groupStarts.enumerated() { hits.append((start + Double(g) * step, i == 0 ? .clickAccent : .click, volume)) }
        }
        func play(at start: Double, skipping muted: [Int]) {
            for (ti, track) in r.tracks.enumerated() where !muted.contains(ti) {
                for (s, v) in track.hits.enumerated() where v > 0 { hits.append((start + Double(s) * step, track.instrument, v)) }
            }
        }

        if spec.echo {
            let voice = DrumSynth.voice(for: tapTracks.map { r.tracks[$0].instrument })
            for _ in 0..<spec.guideCycles {
                for s in tapSteps { hits.append((t0 + Double(s) * step, voice, 0.9)) }
                beatClicks(at: t0, volume: 0.35)
                sections.append(Section(kind: .call, start: t0, end: t0 + cycle))
                t0 += cycle
                beatClicks(at: t0, volume: 0.35)
                for s in tapSteps { targets.append(Target(time: t0 + Double(s) * step, solo: true, visible: false)) }
                sections.append(Section(kind: .response, start: t0, end: t0 + cycle))
                t0 += cycle
            }
        } else {
            for _ in 0..<spec.guideCycles {
                play(at: t0, skipping: [])
                if spec.click { beatClicks(at: t0, volume: 0.45) }
                for s in tapSteps { targets.append(Target(time: t0 + Double(s) * step, solo: false, visible: spec.showLane)) }
                sections.append(Section(kind: .guide, start: t0, end: t0 + cycle))
                t0 += cycle
            }
            for _ in 0..<spec.soloCycles {
                switch spec.solo {
                case .muteTapLine: play(at: t0, skipping: tapTracks.isEmpty ? [] : tapTracks)
                case .clickOnly: beatClicks(at: t0, volume: 0.45)
                case .silent: break
                }
                for s in tapSteps { targets.append(Target(time: t0 + Double(s) * step, solo: true, visible: false)) }
                sections.append(Section(kind: .solo, start: t0, end: t0 + cycle))
                t0 += cycle
            }
        }
        // Land together on the next "one".
        hits.append((t0, .clickAccent, 1))
        if let first = r.tracks.first { hits.append((t0, first.instrument, 0.9)) }
        sections.append(Section(kind: .ending, start: t0, end: t0 + 1.2))

        let length = Int((t0 + 1.2) * sr)
        let events = hits.map { Event(frame: Int(($0.0 * sr).rounded()), instrument: $0.1, velocity: $0.2) }
            .sorted { $0.frame < $1.frame }
        return Arrangement(events: events, length: length, sampleRate: sr, loops: false,
                           targets: targets.sorted { $0.time < $1.time }, sections: sections, cycleSeconds: cycle, stepSeconds: step)
    }

    /// One looping cycle of a rhythm for the Grooves player.
    public static func loop(_ r: Rhythm, bpm: Double, muted: Set<Int> = [], click: Bool = false, sampleRate sr: Double) -> Arrangement {
        let step = r.stepSeconds(bpm: bpm)
        var events: [Event] = []
        for (ti, track) in r.tracks.enumerated() where !muted.contains(ti) {
            for (s, v) in track.hits.enumerated() where v > 0 {
                events.append(Event(frame: Int((Double(s) * step * sr).rounded()), instrument: track.instrument, velocity: v))
            }
        }
        if click {
            for (i, g) in r.groupStarts.enumerated() {
                events.append(Event(frame: Int((Double(g) * step * sr).rounded()), instrument: i == 0 ? .clickAccent : .click, velocity: 0.55))
            }
        }
        let cycle = Double(r.steps) * step
        return Arrangement(events: events.sorted { $0.frame < $1.frame }, length: Int((cycle * sr).rounded()), sampleRate: sr, loops: true,
                           targets: [], sections: [], cycleSeconds: cycle, stepSeconds: step)
    }

    /// A metronome bar (or a gap-trainer block: `play` bars sounding, then `mute` bars silent), looping.
    public static func metronome(bpm: Double, beats: Int, subdivision: Int, accent: Bool, play: Int = 1, mute: Int = 0,
                                 sampleRate sr: Double) -> Arrangement {
        let beat = 60 / bpm
        let bar = beat * Double(beats)
        var events: [Event] = []
        for b in 0..<play {
            for i in 0..<beats {
                let t = Double(b) * bar + Double(i) * beat
                let strong = accent && i == 0
                events.append(Event(frame: Int((t * sr).rounded()), instrument: strong ? .clickAccent : .click, velocity: strong ? 1 : 0.8))
                for s in 1..<max(1, subdivision) {
                    events.append(Event(frame: Int(((t + beat * Double(s) / Double(subdivision)) * sr).rounded()), instrument: .click, velocity: 0.35))
                }
            }
        }
        let total = bar * Double(play + mute)
        let sections = (0..<(play + mute)).map { b in
            Section(kind: b < play ? .guide : .solo, start: Double(b) * bar, end: Double(b + 1) * bar)
        }
        return Arrangement(events: events.sorted { $0.frame < $1.frame }, length: Int((total * sr).rounded()), sampleRate: sr, loops: true,
                           targets: [], sections: sections, cycleSeconds: bar, stepSeconds: beat / Double(max(1, subdivision)))
    }
}
