import Foundation

/// Original generative background music, made sample by sample: a slow dub-flavoured lo-fi riddim.
/// A one-drop beat (kick and rim together on 3), offbeat keys "skanks" thrown into a ping-pong echo,
/// a round sine bass line, a soft pad and the odd melodica-like plink. Warm low-pass, gentle soft clip,
/// no crackle or hiss. It varies every bar, so it never plays exactly the same twice. Nothing recorded, nothing to license.
public struct RiddimMusic: Sendable {
    public let sampleRate: Double
    private var rng = XorShift(seed: 0x51DD)
    private var n = 0
    private var t: Double = 0

    private let bpm = 74.0
    private let swing = 0.1
    private var step = -1
    private var nextStepAt = 0

    // Am9 → Dm9 → Fmaj7 → Em7, two bars each (voicings as MIDI notes), bass roots below.
    private static let chords: [[Int]] = [[57, 60, 64, 67, 71], [50, 57, 60, 64, 65], [53, 57, 60, 64, 67], [52, 55, 59, 62, 64]]
    private static let roots: [Int] = [45, 38, 41, 40]
    /// A minor pentatonic, high register.
    private static let melody: [[Int]] = [[76, 79, 81, 84], [74, 76, 81, 84], [72, 76, 79, 81], [71, 74, 76, 79]]
    /// Bass rhythm per bar (16th steps) and interval above the root.
    private static let bassLines: [[(Int, Int)]] = [
        [(0, 0), (3, 0), (6, 7), (8, 12), (10, 10), (12, 7)],
        [(0, 0), (4, 0), (6, 3), (8, 7), (11, 5), (14, 3)],
        [(0, 0), (3, 12), (6, 7), (10, 0), (12, 5)],
    ]

    private enum Kind: Sendable { case keys, bell, bass, pad }
    private struct Voice: Sendable {
        var kind: Kind
        var freq: Double
        var phase: Double = 0
        var phase2: Double = 0
        var age: Double = 0
        var vel: Double
        var pan: Float
        var delay: Double = 0
    }
    private var voices: [Voice] = []
    private var bassLine = 0

    private var kickAge = 9.0, kickVel = 0.0, kickPhase = 0.0
    private var rimAge = 9.0, rimVel = 0.0
    private var hatAge = 9.0, hatVel = 0.0
    private var hatLP: Float = 0

    private var delayL: [Float]
    private var delayR: [Float]
    private var dPos = 0
    private let dLen: Int
    private var fbLP: Float = 0
    private var lpL: Float = 0, lpR: Float = 0

    public init(sampleRate: Double = 44_100) {
        self.sampleRate = sampleRate
        dLen = Int(sampleRate * 60 / 74 * 0.75)   // dotted eighth, the classic dub delay
        delayL = [Float](repeating: 0, count: dLen)
        delayR = [Float](repeating: 0, count: dLen)
        voices.reserveCapacity(80)
    }

    private static func hz(_ midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }
    private mutating func chance(_ p: Double) -> Bool { rng.range(0, 1) < p }

    private mutating func trigger() {
        step += 1
        let s16 = sampleRate * 60 / bpm / 4
        nextStepAt = n + Int(step % 2 == 0 ? s16 * (1 + swing) : s16 * (1 - swing))

        let bar = step / 16, pos = step % 16, ci = (bar / 2) % 4
        let chord = Self.chords[ci]
        let drums = bar >= 2 && bar % 8 != 7
        if pos == 0 { bassLine = Int(rng.next() % UInt64(Self.bassLines.count)) }

        // Pad on each chord change.
        if pos == 0 && bar % 2 == 0 {
            for m in chord.prefix(3) { voices.append(Voice(kind: .pad, freq: Self.hz(m + 12), vel: 1, pan: Float(rng.range(0.25, 0.75)))) }
        }
        // Skank: short keys chords on 2 and 4, sometimes doubled, all through the echo.
        if pos == 4 || pos == 12 || (pos == 14 && chance(0.2)) {
            for (i, m) in chord.suffix(4).enumerated() {
                voices.append(Voice(kind: .keys, freq: Self.hz(m), vel: pos == 14 ? 0.5 : 0.85, pan: 0.38 + Float(i) * 0.08, delay: Double(i) * 0.006))
            }
        }
        // Bass.
        if bar >= 1, let note = Self.bassLines[bassLine].first(where: { $0.0 == pos }), pos == 0 || chance(0.85) {
            voices.append(Voice(kind: .bass, freq: Self.hz(Self.roots[ci] + note.1), vel: pos == 0 ? 1 : 0.8, pan: 0.5))
        }
        // Plinks.
        if [2, 7, 10, 15].contains(pos), chance(0.12) {
            let m = Self.melody[ci][Int(rng.next() % 4)]
            voices.append(Voice(kind: .bell, freq: Self.hz(m), vel: rng.range(0.6, 1), pan: Float(rng.range(0.2, 0.8))))
        }
        // One drop.
        if drums {
            if pos == 8 { kickAge = 0; kickVel = 1; rimAge = 0; rimVel = 0.8 }
            if pos == 15 && chance(0.15) { rimAge = 0; rimVel = 0.4 }
            if pos % 2 == 0 { hatAge = 0; hatVel = pos % 4 == 0 ? 0.5 : 0.35 }
            else if chance(0.15) { hatAge = 0; hatVel = 0.25 }
        }
        if voices.count > 64 { voices.removeFirst(voices.count - 64) }
    }

    /// One stereo sample, roughly -0.8…0.8.
    public mutating func next() -> (Float, Float) {
        if n >= nextStepAt { trigger() }
        n += 1
        let dt = 1 / sampleRate
        t += dt
        let wow = 1 + 0.002 * sin(2 * .pi * 0.3 * t)
        var dryL = 0.0, dryR = 0.0, sendL = 0.0, sendR = 0.0

        for i in voices.indices {
            voices[i].age += dt
            let v = voices[i]
            let a = v.age - v.delay
            guard a > 0 else { continue }
            var s = 0.0, send = 0.0
            switch v.kind {
            case .keys:
                voices[i].phase += v.freq * wow * dt
                let env = min(1, a / 0.003) * exp(-a / 0.11)
                let p = 2 * .pi * voices[i].phase
                s = (sin(p + 0.8 * exp(-a / 0.05) * sin(p)) + 0.25 * sin(2 * p)) * env * v.vel * 0.05
                send = s * 0.9
            case .bell:
                voices[i].phase += v.freq * wow * dt
                let env = min(1, a / 0.01) * exp(-a / 0.7)
                s = (sin(2 * .pi * voices[i].phase) + 0.2 * sin(4 * .pi * voices[i].phase)) * env * v.vel * 0.035
                send = s * 0.8
            case .bass:
                voices[i].phase += v.freq * dt
                let env = min(1, a / 0.008) * exp(-a / 0.45)
                s = (sin(2 * .pi * voices[i].phase) + 0.15 * sin(4 * .pi * voices[i].phase)) * env * v.vel * 0.22
            case .pad:
                voices[i].phase += v.freq * wow * dt
                voices[i].phase2 += v.freq * 1.004 * wow * dt
                let env = min(1, a / 1.8) * exp(-a / 4.5)
                s = (sin(2 * .pi * voices[i].phase) + sin(2 * .pi * voices[i].phase2)) * env * 0.01
                send = s * 0.4
            }
            let p = Double(v.pan)
            dryL += s * (1 - p) * 2; dryR += s * p * 2
            sendL += send * (1 - p); sendR += send * p
        }
        if n % 1024 == 0 {
            var w = 0
            for v in voices {
                let keep: Bool
                switch v.kind {
                case .keys: keep = v.age < 3
                case .bell: keep = v.age < 8
                case .bass: keep = v.age < 6
                case .pad: keep = v.age < 30
                }
                if keep { voices[w] = v; w += 1 }
            }
            if w < voices.count { voices.removeLast(voices.count - w) }
        }

        var drums = 0.0
        kickAge += dt
        if kickAge < 0.6 {
            let f = 44 + 70 * exp(-kickAge / 0.03)
            kickPhase += f * dt
            drums += sin(2 * .pi * kickPhase) * exp(-kickAge / 0.22) * kickVel * 0.26
        }
        rimAge += dt
        if rimAge < 0.1 {
            drums += (sin(2 * .pi * 1700 * rimAge) * 0.6 + sin(2 * .pi * 470 * rimAge) * 0.4) * exp(-rimAge / 0.012) * rimVel * 0.06
        }
        let noise = rng.bipolar()
        hatAge += dt
        hatLP += 0.6 * (noise - hatLP)
        if hatAge < 0.15 { drums += Double(noise - hatLP) * exp(-hatAge / 0.018) * hatVel * 0.022 }
        let duck = 1 - 0.15 * (kickAge < 0.4 ? exp(-kickAge / 0.12) : 0)

        // Ping-pong dub echo with a darkening feedback path.
        let outL = delayL[dPos], outR = delayR[dPos]
        fbLP += 0.35 * (outR - fbLP)
        delayL[dPos] = Float(sendL) + fbLP * 0.5
        delayR[dPos] = Float(sendR) + outL * 0.5
        dPos = (dPos + 1) % dLen

        let fadeIn = min(1, t / 3)
        var l = Float(((dryL + Double(outL) * 0.75) * duck + drums) * fadeIn)
        var r = Float(((dryR + Double(outR) * 0.75) * duck + drums) * fadeIn)
        lpL += 0.25 * (l - lpL); lpR += 0.25 * (r - lpR)
        l = tanh(lpL * 1.3) * 0.85
        r = tanh(lpR * 1.3) * 0.85
        return (l, r)
    }
}
