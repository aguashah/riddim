import Foundation

/// The drum machine's audio-thread half: plays an `Arrangement` sample-accurately by mixing pre-rendered hits.
/// No allocations while rendering. Lives in the core package so it's optimised even in Debug builds.
public struct Sequencer: @unchecked Sendable {
    public let sampleRate: Double
    /// Every instrument's sample, back to back.
    private let bank: [Float]
    private let offsets: [Int]
    private let lengths: [Int]

    private var events: [Event] = []
    private var length = 1
    private var loops = false
    private var cursor = 0
    /// Frames played since the current arrangement started (keeps counting through loops).
    public private(set) var frame = 0
    public private(set) var playing = false
    /// Set once when a one-shot arrangement reaches its end.
    public var finished = false
    public var gain: Float = 0.9

    private struct Voice { var inst: Int; var pos: Int; var vel: Float }
    private var voices: [Voice]
    private var next = 0

    public init(sampleRate: Double) {
        self.sampleRate = sampleRate
        var bank: [Float] = [], offsets: [Int] = [], lengths: [Int] = []
        for inst in Instrument.allCases {
            let s = DrumSynth.render(inst, sampleRate: sampleRate)
            offsets.append(bank.count); lengths.append(s.count)
            bank += s
        }
        self.bank = bank; self.offsets = offsets; self.lengths = lengths
        voices = [Voice](repeating: Voice(inst: -1, pos: 0, vel: 0), count: 48)
    }

    /// Start an arrangement. `keepPosition` (loops only) carries on from the same point in the cycle, e.g. after a tempo change.
    public mutating func load(_ a: Arrangement, keepPosition: Bool = false) {
        let oldLength = max(1, length), wasLooping = loops && playing
        events = a.events; length = max(1, a.length); loops = a.loops
        if keepPosition && wasLooping && loops {
            let frac = Double(frame % oldLength) / Double(oldLength)
            frame = Int(frac * Double(length))
        } else {
            frame = 0
        }
        let local = loops ? frame % length : frame
        cursor = events.firstIndex { $0.frame >= local } ?? events.count
        playing = true
        finished = false
    }

    public mutating func stop() { playing = false }

    /// Plays a sound right now (your own taps).
    public mutating func hit(_ inst: Instrument, velocity: Float) {
        voices[next] = Voice(inst: inst.rawValue, pos: 0, vel: velocity)
        next = (next + 1) % voices.count
    }

    public mutating func render(into out: UnsafeMutablePointer<Float>, count: Int) {
        for i in 0..<count {
            if playing {
                var local = frame
                if loops {
                    local = frame % length
                    if local == 0 { cursor = 0 }
                }
                while cursor < events.count && events[cursor].frame <= local {
                    let e = events[cursor]
                    voices[next] = Voice(inst: e.instrument.rawValue, pos: 0, vel: e.velocity)
                    next = (next + 1) % voices.count
                    cursor += 1
                }
                frame += 1
                if !loops && frame >= length { playing = false; finished = true }
            }
            var s: Float = 0
            for v in 0..<voices.count where voices[v].inst >= 0 {
                let inst = voices[v].inst
                s += bank[offsets[inst] + voices[v].pos] * voices[v].vel
                voices[v].pos += 1
                if voices[v].pos >= lengths[inst] { voices[v].inst = -1 }
            }
            // Soft limit so stacked hits never clip harshly.
            let x = s * gain
            let a = abs(x)
            out[i] = a <= 0.8 ? x : (x > 0 ? 1 : -1) * (0.8 + 0.2 * tanh((a - 0.8) / 0.2))
        }
    }
}
