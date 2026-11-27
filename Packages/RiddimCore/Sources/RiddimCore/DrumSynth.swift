import Foundation

/// Tiny fast random numbers, safe to use on the audio thread.
public struct XorShift: Sendable {
    private var s: UInt64
    public init(seed: UInt64 = 0x9E37_79B9_7F4A_7C15) { s = seed == 0 ? 1 : seed }
    public mutating func next() -> UInt64 {
        s ^= s << 13; s ^= s >> 7; s ^= s << 17
        return s
    }
    /// -1…1
    public mutating func bipolar() -> Float { Float(Double(next() >> 11) / Double(1 << 53)) * 2 - 1 }
    /// lo…hi
    public mutating func range(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * Double(next() >> 11) / Double(1 << 53) }
}

/// A plain biquad filter (RBJ cookbook).
struct Biquad {
    var b0 = 1.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
    var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

    static func bandpass(_ f: Double, q: Double, sr: Double) -> Biquad {
        let w = 2 * .pi * f / sr, alpha = sin(w) / (2 * q), a0 = 1 + alpha
        return Biquad(b0: alpha / a0, b1: 0, b2: -alpha / a0, a1: -2 * cos(w) / a0, a2: (1 - alpha) / a0)
    }
    static func highpass(_ f: Double, q: Double = 0.707, sr: Double) -> Biquad {
        let w = 2 * .pi * f / sr, alpha = sin(w) / (2 * q), c = cos(w), a0 = 1 + alpha
        return Biquad(b0: (1 + c) / 2 / a0, b1: -(1 + c) / a0, b2: (1 + c) / 2 / a0, a1: -2 * c / a0, a2: (1 - alpha) / a0)
    }
    static func lowpass(_ f: Double, q: Double = 0.707, sr: Double) -> Biquad {
        let w = 2 * .pi * f / sr, alpha = sin(w) / (2 * q), c = cos(w), a0 = 1 + alpha
        return Biquad(b0: (1 - c) / 2 / a0, b1: (1 - c) / a0, b2: (1 - c) / 2 / a0, a1: -2 * c / a0, a2: (1 - alpha) / a0)
    }
    mutating func run(_ x: Double) -> Double {
        let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = x; y2 = y1; y1 = y
        return y
    }
}

/// Synthesised percussion. Every instrument is a short mono sample made from sines, noise and filters,
/// shaped to suggest the real thing (a clave's woody click, a tabla's ringing harmonics, a darbuka's dum and tek).
public enum DrumSynth {
    /// Renders one hit at full velocity. Peak about 0.9.
    public static func render(_ inst: Instrument, sampleRate sr: Double = 48_000) -> [Float] {
        var rng = XorShift(seed: UInt64(inst.rawValue + 1) &* 0x9E37_79B9)
        let spec = shape(inst)
        let n = Int(spec.length * sr)
        var out = [Float](repeating: 0, count: n)
        var noiseFilter: Biquad? = spec.noiseBand.map { b in
            switch b.kind {
            case .band: Biquad.bandpass(b.freq, q: b.q, sr: sr)
            case .high: Biquad.highpass(b.freq, sr: sr)
            case .low: Biquad.lowpass(b.freq, sr: sr)
            }
        }
        var noiseFilter2 = noiseFilter
        var phases = [Double](repeating: 0, count: spec.partials.count)
        for i in 0..<n {
            let t = Double(i) / sr
            var s = 0.0
            for (k, p) in spec.partials.enumerated() {
                let f = p.freq * (1 + p.drop * exp(-t / max(0.001, p.dropTime)))
                phases[k] += f / sr
                s += sin(2 * .pi * phases[k]) * p.amp * exp(-t / p.decay)
            }
            if spec.noiseAmp > 0 {
                var nz = Double(rng.bipolar())
                if var f = noiseFilter { nz = f.run(nz); noiseFilter = f }
                if var f2 = noiseFilter2, spec.noiseBand?.steep == true { nz = f2.run(nz); noiseFilter2 = f2 }
                var env = exp(-t / spec.noiseDecay)
                if inst == .clap { env = clapEnvelope(t) }
                if inst == .guiro { env *= guiroEnvelope(t) }
                if inst == .shaker { env *= min(1, t / 0.006) }
                s += nz * spec.noiseAmp * env
            }
            let attack = min(1, t / 0.0008)
            let tail = min(1, (spec.length - t) / 0.01)
            out[i] = Float(s * attack * tail)
        }
        let peak = out.reduce(Float(0)) { max($0, abs($1)) }
        let gain = peak > 0 ? Float(spec.level) * 0.9 / peak : 0
        return out.map { $0 * gain }
    }

    /// Several hand claps a few ms apart, then a short room tail.
    private static func clapEnvelope(_ t: Double) -> Double {
        var e = 0.0
        for k in 0..<3 { let s = Double(k) * 0.009; if t >= s { e = max(e, exp(-(t - s) / 0.006)) } }
        if t >= 0.027 { e = max(e, 0.75 * exp(-(t - 0.027) / 0.09)) }
        return e
    }

    /// A scraper: a train of little bumps.
    private static func guiroEnvelope(_ t: Double) -> Double {
        let bump = 0.5 + 0.5 * sin(2 * .pi * 70 * t)
        return bump * bump * min(1, t / 0.01)
    }

    struct Partial { var freq: Double; var amp: Double; var decay: Double; var drop: Double = 0; var dropTime: Double = 0.02 }
    struct NoiseBand {
        enum Kind { case band, high, low }
        var kind: Kind; var freq: Double; var q: Double = 1; var steep = false
    }
    struct Shape {
        var length: Double
        var partials: [Partial]
        var noiseAmp = 0.0
        var noiseDecay = 0.05
        var noiseBand: NoiseBand?
        /// Relative loudness (peak).
        var level = 1.0
    }

    static func shape(_ inst: Instrument) -> Shape {
        switch inst {
        case .click:
            Shape(length: 0.05, partials: [Partial(freq: 1500, amp: 1, decay: 0.012), Partial(freq: 3000, amp: 0.3, decay: 0.006)], level: 0.7)
        case .clickAccent:
            Shape(length: 0.06, partials: [Partial(freq: 2200, amp: 1, decay: 0.014), Partial(freq: 4400, amp: 0.3, decay: 0.006)], level: 0.95)
        case .clave:
            Shape(length: 0.12, partials: [Partial(freq: 2480, amp: 1, decay: 0.028), Partial(freq: 5020, amp: 0.15, decay: 0.01)], level: 0.9)
        case .woodblock:
            Shape(length: 0.1, partials: [Partial(freq: 1050, amp: 1, decay: 0.03), Partial(freq: 2900, amp: 0.25, decay: 0.012)],
                  noiseAmp: 0.3, noiseDecay: 0.004, noiseBand: NoiseBand(kind: .band, freq: 2500, q: 2), level: 0.8)
        case .bell:
            Shape(length: 0.5, partials: [Partial(freq: 940, amp: 1, decay: 0.18), Partial(freq: 2440, amp: 0.45, decay: 0.09),
                                          Partial(freq: 3960, amp: 0.2, decay: 0.05)], level: 0.75)
        case .bellLow:
            Shape(length: 0.7, partials: [Partial(freq: 620, amp: 1, decay: 0.25), Partial(freq: 1610, amp: 0.4, decay: 0.12),
                                          Partial(freq: 2700, amp: 0.15, decay: 0.06)], level: 0.65)
        case .kick:
            Shape(length: 0.45, partials: [Partial(freq: 48, amp: 1, decay: 0.22, drop: 1.8, dropTime: 0.03)],
                  noiseAmp: 0.15, noiseDecay: 0.003, noiseBand: NoiseBand(kind: .low, freq: 3000), level: 1)
        case .snare:
            Shape(length: 0.3, partials: [Partial(freq: 190, amp: 0.7, decay: 0.05, drop: 0.3, dropTime: 0.01), Partial(freq: 330, amp: 0.3, decay: 0.03)],
                  noiseAmp: 0.9, noiseDecay: 0.08, noiseBand: NoiseBand(kind: .band, freq: 3200, q: 0.6), level: 0.8)
        case .rim:
            Shape(length: 0.08, partials: [Partial(freq: 1720, amp: 1, decay: 0.012), Partial(freq: 480, amp: 0.5, decay: 0.02)],
                  noiseAmp: 0.4, noiseDecay: 0.004, noiseBand: NoiseBand(kind: .high, freq: 2000), level: 0.75)
        case .hat:
            Shape(length: 0.08, partials: [], noiseAmp: 1, noiseDecay: 0.022, noiseBand: NoiseBand(kind: .high, freq: 7500, steep: true), level: 0.45)
        case .hatOpen:
            Shape(length: 0.35, partials: [], noiseAmp: 1, noiseDecay: 0.13, noiseBand: NoiseBand(kind: .high, freq: 6500, steep: true), level: 0.45)
        case .shaker:
            Shape(length: 0.09, partials: [], noiseAmp: 1, noiseDecay: 0.03, noiseBand: NoiseBand(kind: .band, freq: 6000, q: 1.2, steep: true), level: 0.35)
        case .clap:
            Shape(length: 0.3, partials: [], noiseAmp: 1, noiseDecay: 0.08, noiseBand: NoiseBand(kind: .band, freq: 1300, q: 1.1), level: 0.8)
        case .skank:
            // A short muted guitar/keys chord: A minor stab with a pick "chk".
            Shape(length: 0.16, partials: [Partial(freq: 220, amp: 0.6, decay: 0.05), Partial(freq: 261.6, amp: 0.55, decay: 0.05),
                                           Partial(freq: 329.6, amp: 0.55, decay: 0.05), Partial(freq: 440, amp: 0.35, decay: 0.04),
                                           Partial(freq: 659, amp: 0.2, decay: 0.03)],
                  noiseAmp: 0.5, noiseDecay: 0.01, noiseBand: NoiseBand(kind: .band, freq: 2400, q: 1.5), level: 0.6)
        case .conga:
            Shape(length: 0.4, partials: [Partial(freq: 320, amp: 1, decay: 0.16, drop: 0.08, dropTime: 0.02), Partial(freq: 690, amp: 0.15, decay: 0.05)],
                  noiseAmp: 0.15, noiseDecay: 0.006, noiseBand: NoiseBand(kind: .band, freq: 1500, q: 1), level: 0.85)
        case .congaSlap:
            Shape(length: 0.15, partials: [Partial(freq: 410, amp: 0.6, decay: 0.03), Partial(freq: 960, amp: 0.3, decay: 0.02)],
                  noiseAmp: 0.9, noiseDecay: 0.025, noiseBand: NoiseBand(kind: .band, freq: 2200, q: 0.9), level: 0.85)
        case .tumba:
            Shape(length: 0.5, partials: [Partial(freq: 205, amp: 1, decay: 0.22, drop: 0.1, dropTime: 0.02), Partial(freq: 470, amp: 0.12, decay: 0.06)],
                  noiseAmp: 0.1, noiseDecay: 0.006, noiseBand: NoiseBand(kind: .band, freq: 1000, q: 1), level: 0.9)
        case .djembeBass:
            Shape(length: 0.4, partials: [Partial(freq: 80, amp: 1, decay: 0.16, drop: 0.6, dropTime: 0.015)],
                  noiseAmp: 0.2, noiseDecay: 0.005, noiseBand: NoiseBand(kind: .low, freq: 1200), level: 1)
        case .djembeTone:
            Shape(length: 0.3, partials: [Partial(freq: 360, amp: 1, decay: 0.1, drop: 0.05), Partial(freq: 760, amp: 0.3, decay: 0.05)],
                  noiseAmp: 0.15, noiseDecay: 0.005, noiseBand: NoiseBand(kind: .band, freq: 1800, q: 1), level: 0.85)
        case .djembeSlap:
            Shape(length: 0.15, partials: [Partial(freq: 620, amp: 0.4, decay: 0.03)],
                  noiseAmp: 1, noiseDecay: 0.03, noiseBand: NoiseBand(kind: .band, freq: 3000, q: 0.8), level: 0.9)
        case .bayan:
            // Tabla bass drum: deep, with the player's palm pushing the pitch up ("ge").
            Shape(length: 0.7, partials: [Partial(freq: 105, amp: 1, decay: 0.3, drop: -0.25, dropTime: 0.12)],
                  noiseAmp: 0.1, noiseDecay: 0.005, noiseBand: NoiseBand(kind: .low, freq: 800), level: 0.95)
        case .dayan:
            // Tabla treble drum: the black syahi patch makes its overtones harmonic, so it rings like a note.
            Shape(length: 0.25, partials: [Partial(freq: 520, amp: 1, decay: 0.09), Partial(freq: 1040, amp: 0.5, decay: 0.06),
                                           Partial(freq: 1560, amp: 0.3, decay: 0.04), Partial(freq: 2080, amp: 0.2, decay: 0.03)],
                  noiseAmp: 0.15, noiseDecay: 0.003, noiseBand: NoiseBand(kind: .high, freq: 2000), level: 0.7)
        case .dayanRing:
            Shape(length: 0.8, partials: [Partial(freq: 520, amp: 1, decay: 0.35), Partial(freq: 1040, amp: 0.4, decay: 0.2),
                                           Partial(freq: 1560, amp: 0.25, decay: 0.12)], level: 0.6)
        case .dum:
            Shape(length: 0.5, partials: [Partial(freq: 96, amp: 1, decay: 0.2, drop: 0.3, dropTime: 0.02), Partial(freq: 210, amp: 0.25, decay: 0.06)],
                  noiseAmp: 0.1, noiseDecay: 0.006, noiseBand: NoiseBand(kind: .low, freq: 1500), level: 1)
        case .tek:
            Shape(length: 0.1, partials: [Partial(freq: 2350, amp: 0.6, decay: 0.012), Partial(freq: 880, amp: 0.3, decay: 0.02)],
                  noiseAmp: 0.7, noiseDecay: 0.008, noiseBand: NoiseBand(kind: .high, freq: 2500), level: 0.75)
        case .taiko:
            Shape(length: 0.9, partials: [Partial(freq: 62, amp: 1, decay: 0.35, drop: 0.4, dropTime: 0.03), Partial(freq: 140, amp: 0.3, decay: 0.12)],
                  noiseAmp: 0.4, noiseDecay: 0.02, noiseBand: NoiseBand(kind: .low, freq: 600), level: 1)
        case .taikoSmall:
            Shape(length: 0.15, partials: [Partial(freq: 520, amp: 0.8, decay: 0.03), Partial(freq: 1180, amp: 0.3, decay: 0.015)],
                  noiseAmp: 0.5, noiseDecay: 0.01, noiseBand: NoiseBand(kind: .band, freq: 2000, q: 1), level: 0.6)
        case .taikoKa:
            Shape(length: 0.08, partials: [Partial(freq: 1850, amp: 1, decay: 0.012), Partial(freq: 3400, amp: 0.3, decay: 0.006)],
                  noiseAmp: 0.4, noiseDecay: 0.004, noiseBand: NoiseBand(kind: .high, freq: 3000), level: 0.75)
        case .cymbal:
            Shape(length: 0.8, partials: [Partial(freq: 540, amp: 0.2, decay: 0.2), Partial(freq: 845, amp: 0.2, decay: 0.18),
                                          Partial(freq: 1370, amp: 0.15, decay: 0.15), Partial(freq: 2210, amp: 0.1, decay: 0.12)],
                  noiseAmp: 1, noiseDecay: 0.22, noiseBand: NoiseBand(kind: .band, freq: 4500, q: 0.5), level: 0.6)
        case .guiro:
            Shape(length: 0.12, partials: [], noiseAmp: 1, noiseDecay: 0.06, noiseBand: NoiseBand(kind: .band, freq: 3800, q: 1.5), level: 0.4)
        case .triangle:
            Shape(length: 0.7, partials: [Partial(freq: 2110, amp: 1, decay: 0.3), Partial(freq: 5650, amp: 0.4, decay: 0.2),
                                          Partial(freq: 8930, amp: 0.2, decay: 0.12)], level: 0.35)
        case .surdo:
            Shape(length: 0.8, partials: [Partial(freq: 58, amp: 1, decay: 0.32, drop: 0.35, dropTime: 0.03)],
                  noiseAmp: 0.2, noiseDecay: 0.006, noiseBand: NoiseBand(kind: .low, freq: 900), level: 1)
        case .tamborim:
            Shape(length: 0.08, partials: [Partial(freq: 760, amp: 0.8, decay: 0.02), Partial(freq: 1900, amp: 0.3, decay: 0.01)],
                  noiseAmp: 0.6, noiseDecay: 0.01, noiseBand: NoiseBand(kind: .band, freq: 3200, q: 1), level: 0.7)
        case .ride:
            Shape(length: 0.7, partials: [Partial(freq: 3020, amp: 0.4, decay: 0.08), Partial(freq: 4870, amp: 0.25, decay: 0.2),
                                          Partial(freq: 6120, amp: 0.2, decay: 0.3)],
                  noiseAmp: 0.6, noiseDecay: 0.25, noiseBand: NoiseBand(kind: .high, freq: 5000), level: 0.45)
        }
    }

    /// Instrument used to play a tap line on its own (echo calls, previews).
    public static func voice(for line: [Instrument]) -> Instrument {
        line.first { ![.shaker, .hat].contains($0) } ?? .clave
    }
}

/// Short synthesized sounds (button pops, chimes, fanfares) as 16-bit mono WAV data.
public enum Synth {
    public enum Wave: Sendable { case sine, bell, soft }

    public struct Note: Sendable {
        public var freq: Double
        public var start: Double
        public var length: Double
        public var volume: Double
        public var wave: Wave
        /// Pitch glide to this frequency over the note (for pops and swooshes).
        public var glideTo: Double?
        public init(_ freq: Double, at start: Double, for length: Double, volume: Double = 0.3, wave: Wave = .bell, glideTo: Double? = nil) {
            self.freq = freq; self.start = start; self.length = length; self.volume = volume; self.wave = wave; self.glideTo = glideTo
        }
    }

    public static func render(_ notes: [Note], sampleRate: Double = 44_100) -> [Float] {
        let end = notes.map { $0.start + $0.length }.max() ?? 0
        var out = [Float](repeating: 0, count: Int(end * sampleRate) + 1)
        for n in notes {
            let s0 = Int(n.start * sampleRate)
            let count = Int(n.length * sampleRate)
            var phase = 0.0
            for i in 0..<count where s0 + i < out.count {
                let tt = Double(i) / sampleRate
                let k = tt / n.length
                let f = n.glideTo.map { n.freq + ($0 - n.freq) * k } ?? n.freq
                phase += f / sampleRate
                let attack = min(1, tt * 300)
                let release = min(1, (n.length - tt) * 60)
                let v: Double
                switch n.wave {
                case .sine:
                    v = sin(2 * .pi * phase) * attack * release
                case .bell:
                    v = (sin(2 * .pi * phase) + 0.35 * sin(4 * .pi * phase) + 0.12 * sin(2 * .pi * phase * 3.01))
                        / 1.47 * attack * exp(-tt * 6) * release
                case .soft:
                    v = (sin(2 * .pi * phase) + 0.3 * sin(6 * .pi * phase)) / 1.3 * attack * release * (1 - 0.5 * k)
                }
                out[s0 + i] += Float(v * n.volume)
            }
        }
        return out.map { max(-1, min(1, $0)) }
    }

    /// Mixes drum hits into a buffer (for the splash fill and previews).
    public static func drums(_ hits: [(Instrument, Double, Float)], length: Double, sampleRate: Double = 44_100) -> [Float] {
        var out = [Float](repeating: 0, count: Int(length * sampleRate))
        var cache: [Instrument: [Float]] = [:]
        for (inst, at, vel) in hits {
            let s = cache[inst] ?? DrumSynth.render(inst, sampleRate: sampleRate)
            cache[inst] = s
            let s0 = Int(at * sampleRate)
            for i in s.indices where s0 + i < out.count { out[s0 + i] += s[i] * vel * 0.8 }
        }
        let peak = out.reduce(Float(0)) { max($0, abs($1)) }
        return peak > 0.95 ? out.map { $0 * 0.95 / peak } : out
    }

    public static func wav(_ samples: [Float], sampleRate: Int = 44_100) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let ints = samples.map { Int16(max(-1, min(1, $0)) * Float(Int16.max)) }
        let bytes = UInt32(ints.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + bytes); d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(UInt32(sampleRate)); u32(UInt32(sampleRate) * 2); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(bytes)
        ints.withUnsafeBytes { d.append(contentsOf: $0) }
        return d
    }
}
