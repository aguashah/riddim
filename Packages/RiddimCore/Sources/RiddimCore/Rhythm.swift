import Foundation

/// Where a rhythm comes from. Drives the sections of the Grooves tab.
public enum Region: String, CaseIterable, Sendable, Identifiable {
    case basics, caribbean, latinAmerica, africa, middleEast, southAsia, eastAsia, europe, northAmerica

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .basics: "Basics"
        case .caribbean: "Caribbean"
        case .latinAmerica: "Latin America"
        case .africa: "Africa"
        case .middleEast: "Middle East & Persia"
        case .southAsia: "India"
        case .eastAsia: "East Asia"
        case .europe: "Europe"
        case .northAmerica: "North America"
        }
    }

    public var symbol: String {
        switch self {
        case .basics: "metronome.fill"
        case .caribbean: "sun.max.fill"
        case .latinAmerica: "leaf.fill"
        case .africa: "circle.hexagongrid.fill"
        case .middleEast: "moon.stars.fill"
        case .southAsia: "hands.clap.fill"
        case .eastAsia: "wind"
        case .europe: "music.note.house.fill"
        case .northAmerica: "music.quarternote.3"
        }
    }
}

/// Every sound the drum machine can make. All synthesised in code (see `DrumSynth`), nothing sampled.
public enum Instrument: Int, CaseIterable, Sendable {
    case click, clickAccent, clave, bell, bellLow, kick, snare, rim, hat, hatOpen, shaker, clap, skank
    case conga, congaSlap, tumba, djembeBass, djembeTone, djembeSlap
    case bayan, dayan, dayanRing, dum, tek, taiko, taikoSmall, taikoKa, cymbal, woodblock, guiro, triangle, surdo, tamborim, ride

    public var name: String {
        switch self {
        case .click, .clickAccent: "Click"
        case .clave: "Clave"
        case .bell: "Bell"
        case .bellLow: "Low bell"
        case .kick: "Kick"
        case .snare: "Snare"
        case .rim: "Rim"
        case .hat: "Hi-hat"
        case .hatOpen: "Open hat"
        case .shaker: "Shaker"
        case .clap: "Claps"
        case .skank: "Guitar skank"
        case .conga: "Conga"
        case .congaSlap: "Conga slap"
        case .tumba: "Tumba"
        case .djembeBass: "Djembe bass"
        case .djembeTone: "Djembe tone"
        case .djembeSlap: "Djembe slap"
        case .bayan: "Bayan"
        case .dayan: "Dayan"
        case .dayanRing: "Dayan (ringing)"
        case .dum: "Dum"
        case .tek: "Tek"
        case .taiko: "Ōdaiko"
        case .taikoSmall: "Shime-daiko"
        case .taikoKa: "Ka (rim)"
        case .cymbal: "Cymbals"
        case .woodblock: "Woodblock"
        case .guiro: "Guacharaca"
        case .triangle: "Triangle"
        case .surdo: "Surdo"
        case .tamborim: "Tamborim"
        case .ride: "Ride cymbal"
        }
    }
}

/// One instrument's part over one cycle. Written as a string: `X` accent, `x` normal, `o` soft, `.` rest (spaces ignored).
public struct Track: Sendable, Equatable {
    public let instrument: Instrument
    /// Velocity per step, 0 = rest.
    public let hits: [Float]
    public let label: String

    public init(_ instrument: Instrument, _ pattern: String, label: String? = nil) {
        self.instrument = instrument
        self.label = label ?? instrument.name
        hits = pattern.compactMap { c -> Float? in
            switch c {
            case "X": 1.0
            case "x": 0.78
            case "o": 0.45
            case ".", "-": 0
            default: nil
            }
        }
    }

    public var steps: [Int] { hits.indices.filter { hits[$0] > 0 } }
}

/// A rhythm from somewhere in the world: its parts, how to count it, and the line you tap.
public struct Rhythm: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let origin: String
    public let flag: String
    public let region: Region
    public let meter: String
    /// Steps in one cycle (16 for a bar of 16ths, 12 for 12/8, 7 for 7/8 …).
    public let steps: Int
    /// How many steps make one beat at the given BPM.
    public let stepsPerBeat: Int
    /// Beat groups in steps, e.g. 7/8 = [2, 2, 3]. Sums to `steps`. Drawn as ticks and clicked in count-ins.
    public let groups: [Int]
    public let tracks: [Track]
    /// Which tracks the learner taps (their hits combined). Muted when you play the line yourself.
    public let tapTracks: [Int]
    /// What you tap, in words ("the clave", "the claps").
    public let tapName: String
    public let bpm: Int
    public let bpmRange: ClosedRange<Int>
    public let counting: String
    public let about: String
    public let fact: String
    /// A common teaching version. Real players vary it.
    public let simplified: Bool

    public init(id: String, name: String, origin: String, flag: String, region: Region, meter: String,
                steps: Int, stepsPerBeat: Int, groups: [Int]? = nil, tracks: [Track], tap: [Int] = [0], tapName: String,
                bpm: Int, bpmRange: ClosedRange<Int>, counting: String, about: String, fact: String, simplified: Bool = true) {
        self.id = id; self.name = name; self.origin = origin; self.flag = flag; self.region = region; self.meter = meter
        self.steps = steps; self.stepsPerBeat = stepsPerBeat
        self.groups = groups ?? Array(repeating: stepsPerBeat, count: steps / max(1, stepsPerBeat))
        self.tracks = tracks; self.tapTracks = tap; self.tapName = tapName
        self.bpm = bpm; self.bpmRange = bpmRange; self.counting = counting; self.about = about; self.fact = fact
        self.simplified = simplified
    }

    /// Steps you tap in one cycle.
    public var tapSteps: [Int] { Self.steps(of: tapTracks, in: tracks) }
    public static func steps(of tracks: [Int], in all: [Track]) -> [Int] {
        Array(Set(tracks.flatMap { all[$0].steps })).sorted()
    }
    public var beatsPerCycle: Double { Double(steps) / Double(stepsPerBeat) }
    /// Steps where a beat group starts.
    public var groupStarts: [Int] {
        var out: [Int] = [], s = 0
        for g in groups { out.append(s); s += g }
        return out
    }
    public func stepSeconds(bpm: Double) -> Double { 60 / bpm / Double(stepsPerBeat) }
}
