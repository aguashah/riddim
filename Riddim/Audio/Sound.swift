import AVFoundation
import Foundation
import RiddimCore

/// One shared audio session. `.playback` so the drums and music play with the silent switch on (each layer has its own
/// toggle on the Me tab); `.mixWithOthers` so your own music keeps playing underneath. A 5 ms IO buffer keeps taps tight.
@MainActor
enum AudioSession {
    static var ready = false
    static func prepare() {
        guard !ready else { return }
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try s.setPreferredIOBufferDuration(0.005)
            try s.setActive(true)
            ready = true
        } catch {
            print("Riddim audio: session error \(error)")
        }
    }

    /// True when the sound goes out over Bluetooth, which adds a lot of delay.
    static var isBluetooth: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains {
            [.bluetoothA2DP, .bluetoothLE, .bluetoothHFP].contains($0.portType)
        }
    }
}

/// Pre-rendered synth sounds, played with AVAudioPlayer.
@MainActor
private final class SoundBank<Key: Hashable> {
    private var players: [Key: AVAudioPlayer] = [:]
    private let make: (Key) -> [Float]
    init(samples make: @escaping (Key) -> [Float]) { self.make = make }

    func play(_ k: Key, volume: Float = 0.7) {
        AudioSession.prepare()
        if players[k] == nil {
            players[k] = try? AVAudioPlayer(data: Synth.wav(make(k)))
            players[k]?.prepareToPlay()
        }
        guard let p = players[k] else { return }
        p.volume = volume
        p.currentTime = 0
        p.play()
    }
}

// MARK: - UI sound effects

/// Game-style sounds for buttons, answers and celebrations. All synthesised.
@MainActor
enum SFX {
    enum Sound: Hashable { case tap, select, tab, correct, almost, wrong, complete, fail, rankUp, record, streak, start, splash, splashOut }

    static var enabled: Bool { UserDefaults.standard.object(forKey: "sfx") as? Bool ?? true }

    private static let bank = SoundBank<Sound>(samples: { s in
        switch s {
        case .splash:
            // A little drum fill: tumba, conga and clave rolling into a big downbeat.
            let roll: [(Instrument, Double, Float)] = [
                (.conga, 0.0, 0.5), (.conga, 0.11, 0.6), (.tumba, 0.22, 0.7), (.congaSlap, 0.33, 0.7),
                (.clave, 0.44, 0.8), (.clave, 0.55, 0.8), (.conga, 0.66, 0.8), (.tumba, 0.72, 0.9),
                (.kick, 0.88, 1), (.cymbal, 0.88, 0.7), (.bell, 0.88, 0.6),
            ]
            return Synth.drums(roll, length: 2.0)
        case .splashOut:
            return Synth.drums([(.taikoKa, 0, 0.6), (.clave, 0.09, 0.8)], length: 0.4)
        default:
            return Synth.render(notes(s))
        }
    })

    private static func notes(_ s: Sound) -> [Synth.Note] {
        switch s {
        case .splash, .splashOut: []
        case .tap: [.init(480, at: 0, for: 0.07, volume: 0.22, wave: .sine, glideTo: 760)]
        case .select: [.init(700, at: 0, for: 0.06, volume: 0.18, wave: .sine, glideTo: 900)]
        case .tab: [.init(1200, at: 0, for: 0.04, volume: 0.1, wave: .sine)]
        case .start: [.init(380, at: 0, for: 0.14, volume: 0.25, wave: .sine, glideTo: 1100)]
        case .correct: [.init(1046.5, at: 0, for: 0.35, volume: 0.32), .init(1318.5, at: 0.09, for: 0.5, volume: 0.32)]
        case .almost: [.init(1046.5, at: 0, for: 0.4, volume: 0.28)]
        case .wrong: [.init(233.08, at: 0, for: 0.16, volume: 0.32, wave: .soft), .init(185.0, at: 0.15, for: 0.28, volume: 0.32, wave: .soft)]
        case .complete:
            [.init(523.25, at: 0, for: 0.3), .init(659.25, at: 0.09, for: 0.3), .init(783.99, at: 0.18, for: 0.3),
             .init(1046.5, at: 0.27, for: 1.0, volume: 0.32), .init(1318.5, at: 0.27, for: 1.0, volume: 0.18),
             .init(1567.98, at: 0.27, for: 1.0, volume: 0.12)]
        case .fail:
            [.init(392.0, at: 0, for: 0.3, volume: 0.25), .init(329.63, at: 0.15, for: 0.5, volume: 0.25)]
        case .streak: [.init(987.77, at: 0, for: 0.09, volume: 0.25, wave: .sine), .init(1318.5, at: 0.08, for: 0.3, volume: 0.25)]
        case .record:
            [.init(783.99, at: 0, for: 0.25), .init(1046.5, at: 0.1, for: 0.25), .init(1318.5, at: 0.2, for: 0.25),
             .init(1567.98, at: 0.3, for: 1.1, volume: 0.3), .init(2093.0, at: 0.3, for: 1.1, volume: 0.12)]
        case .rankUp:
            [.init(523.25, at: 0, for: 0.25), .init(659.25, at: 0.1, for: 0.25), .init(783.99, at: 0.2, for: 0.25),
             .init(1046.5, at: 0.3, for: 0.25), .init(1318.5, at: 0.4, for: 0.25),
             .init(1046.5, at: 0.55, for: 1.6, volume: 0.28), .init(1318.5, at: 0.55, for: 1.6, volume: 0.22),
             .init(1567.98, at: 0.55, for: 1.6, volume: 0.2), .init(2093.0, at: 0.55, for: 1.6, volume: 0.1)]
        }
    }

    static func play(_ s: Sound) {
        guard enabled else { return }
        bank.play(s, volume: s == .tap || s == .tab ? 0.35 : 0.7)
    }
}

// MARK: - Background music

/// Generated dub-flavoured lo-fi (see `RiddimMusic`), so it never repeats exactly and needs no licence.
/// A licensed track (an .mp3 or .m4a in the bundle) would loop instead.
///
/// It steps down as you go deeper: full on home screens, quieter and muffled in lessons, and silent while you tap,
/// because a second tempo underneath would wreck your timing.
@MainActor
final class Music {
    static let shared = Music()
    static var enabled: Bool { UserDefaults.standard.object(forKey: "music") as? Bool ?? true }

    enum Level: Int, Comparable {
        case tapping, lesson, home
        static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
        var volume: Float { [0, 0.42, 0.7][rawValue] }
        var cutoff: Float { [500, 3500, 18_000][rawValue] }
    }

    private let engine = AVAudioEngine()
    private let filter = AVAudioUnitEQ(numberOfBands: 1)
    private var source: AVAudioSourceNode?
    private var track: AVAudioPlayer?
    private var requests: [UUID: Level] = [:]
    private var fade: Timer?

    private init() {
        let band = filter.bands[0]
        band.filterType = .lowPass
        band.frequency = Level.home.cutoff
        band.bypass = false
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restartIfNeeded() }
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restartIfNeeded() }
        }
    }

    private var level: Level { requests.values.min() ?? .home }

    private func restartIfNeeded() {
        guard Self.enabled, source != nil, !engine.isRunning, level > .tapping else { return }
        start()
    }

    private func start() {
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
        } catch {
            print("Riddim audio: music start failed \(error)")
        }
    }

    var isPlaying: Bool { track?.isPlaying ?? engine.isRunning }

    @discardableResult
    func enter(_ level: Level) -> UUID {
        let id = UUID()
        requests[id] = level
        update()
        return id
    }

    func leave(_ id: UUID?) {
        guard let id else { return }
        requests[id] = nil
        update()
    }

    func update() {
        if Self.enabled && level > .tapping { fadeIn() } else { fadeOut() }
    }

    private func setUp() {
        guard source == nil, track == nil else { return }
        AudioSession.prepare()
        if let url = ["mp3", "m4a"].lazy.compactMap({ Bundle.main.url(forResource: nil, withExtension: $0) }).first,
           let p = try? AVAudioPlayer(contentsOf: url) {
            p.numberOfLoops = -1
            p.volume = 0
            track = p
            return
        }
        let gen = MusicBox()
        let format = AVAudioFormat(standardFormatWithSampleRate: gen.sampleRate, channels: 2)!
        let node = Self.makeSourceNode(gen, format: format)
        engine.attach(node)
        engine.attach(filter)
        engine.connect(node, to: filter, format: format)
        engine.connect(filter, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0
        source = node
    }

    nonisolated private static func makeSourceNode(_ gen: MusicBox, format: AVAudioFormat) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, abl -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(abl)
            guard buffers.count >= 2,
                  let l = buffers[0].mData?.assumingMemoryBound(to: Float.self),
                  let r = buffers[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            for i in 0..<Int(frameCount) {
                let s = gen.next()
                l[i] = s.0; r[i] = s.1
            }
            return noErr
        }
    }

    private var volume: Float {
        get { track?.volume ?? engine.mainMixerNode.outputVolume }
        set { if let track { track.volume = newValue } else { engine.mainMixerNode.outputVolume = newValue } }
    }

    private func fadeIn() {
        setUp()
        if let track { if !track.isPlaying { track.play() } } else if !engine.isRunning { start() }
        let l = level
        ramp(volume: l.volume, cutoff: l.cutoff, seconds: 1.5, then: nil)
    }

    private func fadeOut() {
        guard source != nil || track != nil else { return }
        ramp(volume: 0, cutoff: Level.tapping.cutoff, seconds: 1.0) { [weak self] in
            guard let self, !(Self.enabled && self.level > .tapping) else { return }
            if let t = self.track { t.pause() } else { self.engine.pause() }
        }
    }

    private func ramp(volume target: Float, cutoff: Float, seconds: Double, then done: (() -> Void)?) {
        fade?.invalidate()
        let startVolume = volume
        let startCutoff = filter.bands[0].frequency
        let steps = 40
        var n = 0
        fade = Timer.scheduledTimer(withTimeInterval: seconds / Double(steps), repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self else { t.invalidate(); return }
                n += 1
                let k = Float(n) / Float(steps)
                let eased = k * k * (3 - 2 * k)
                self.volume = startVolume + (target - startVolume) * eased
                self.filter.bands[0].frequency = startCutoff * pow(cutoff / startCutoff, eased)
                if n >= steps { t.invalidate(); done?() }
            }
        }
    }
}

/// Holds the generator for the audio thread. Only the render callback touches it after setup.
private final class MusicBox: @unchecked Sendable {
    private var gen = RiddimMusic()
    var sampleRate: Double { gen.sampleRate }
    func next() -> (Float, Float) { gen.next() }
}
