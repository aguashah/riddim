import AVFoundation
import os
import QuartzCore
import RiddimCore

/// Plays arrangements sample-accurately and maps your taps onto the same clock.
///
/// Timing: every render callback records which sequencer frame starts the buffer and the host time it will be heard.
/// A touch's timestamp (same clock as `CACurrentMediaTime`) then converts to "seconds into the arrangement",
/// after removing the output latency (bigger on Bluetooth) and the user's calibration offset.
@MainActor
final class RhythmEngine {
    static let shared = RhythmEngine()

    private let engine = AVAudioEngine()
    private var node: AVAudioSourceNode?
    private let box = Box()
    private(set) var sampleRate: Double = 48_000
    private var ready = false

    /// Seconds to subtract from every tap (from the calibration screen). Positive = you or your headphones are late.
    var calibration: Double {
        get { UserDefaults.standard.double(forKey: "calibration") }
        set { UserDefaults.standard.set(newValue, forKey: "calibration") }
    }
    static var tapSoundOn: Bool { UserDefaults.standard.object(forKey: "tapSound") as? Bool ?? true }

    private init() {
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restart() }
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restart() }
        }
    }

    func prepare() {
        guard !ready else { return }
        AudioSession.prepare()
        let sr = AVAudioSession.sharedInstance().sampleRate > 0 ? AVAudioSession.sharedInstance().sampleRate : 48_000
        sampleRate = sr
        box.seq = Sequencer(sampleRate: sr)
        let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        let n = Self.makeNode(box, format: format)
        engine.attach(n)
        engine.connect(n, to: engine.mainMixerNode, format: format)
        node = n
        ready = true
        start()
    }

    private func start() {
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning { try engine.start() }
        } catch {
            print("Riddim audio: engine start failed \(error)")
        }
    }

    private func restart() {
        guard ready, !engine.isRunning else { return }
        start()
    }

    // MARK: Playback

    /// Start an arrangement from the top.
    func play(_ a: Arrangement) {
        prepare(); start()
        box.shared.withLock { $0.pending = a; $0.keepPosition = false; $0.finished = false; $0.playing = true; $0.anchorHost = 0 }
    }

    /// Replace a looping arrangement in place (tempo or mute change) without jumping.
    func swap(_ a: Arrangement) {
        box.shared.withLock { $0.pending = a; $0.keepPosition = true; $0.playing = true }
    }

    func stop() { box.shared.withLock { $0.stop = true; $0.pending = nil; $0.playing = false } }

    /// Plays one sound right now (your own taps).
    func hit(_ inst: Instrument, velocity: Float = 0.7) {
        prepare()
        box.shared.withLock { s in
            if s.hitCount < s.hits.count { s.hits[s.hitCount] = (inst, velocity); s.hitCount += 1 }
        }
    }

    var isPlaying: Bool { box.shared.withLock { $0.playing } }
    /// One-shot arrangement reached its end.
    var isFinished: Bool { box.shared.withLock { $0.finished } }

    // MARK: Clock

    private static let ticksToSeconds: Double = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return Double(info.numer) / Double(info.denom) / 1e9
    }()

    private var outputLatency: Double { AVAudioSession.sharedInstance().outputLatency }

    /// Seconds into the arrangement that are being heard at host time `t` (seconds, CACurrentMediaTime clock).
    private func arrangementTime(atHost t: Double) -> Double? {
        let (host, frame) = box.shared.withLock { ($0.anchorHost, $0.anchorFrame) }
        guard host > 0 else { return nil }
        let anchor = Double(host) * Self.ticksToSeconds + outputLatency
        return Double(frame) / sampleRate + (t - anchor)
    }

    /// What's being heard now, in arrangement seconds.
    func playhead() -> Double? { arrangementTime(atHost: CACurrentMediaTime()) }

    /// A touch (UITouch.timestamp) in arrangement seconds, calibration applied.
    func time(ofTouch timestamp: TimeInterval) -> Double? {
        arrangementTime(atHost: timestamp).map { $0 - calibration }
    }

    // MARK: Audio thread

    /// Shared between the main thread and the render callback. The render side only uses `withLockIfAvailable`.
    final class Box: @unchecked Sendable {
        struct Shared {
            var pending: Arrangement?
            var keepPosition = false
            var stop = false
            var playing = false
            var finished = false
            var hits: [(Instrument, Float)] = Array(repeating: (.click, 0), count: 16)
            var hitCount = 0
            var anchorHost: UInt64 = 0
            var anchorFrame = 0
        }
        let shared = OSAllocatedUnfairLock(initialState: Shared())
        /// Audio-thread only after setup.
        var seq = Sequencer(sampleRate: 48_000)
    }

    nonisolated private static func makeNode(_ box: Box, format: AVAudioFormat) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, timestamp, frameCount, abl -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(abl)
            guard let out = buffers[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let host = timestamp.pointee.mHostTime
            box.shared.withLockIfAvailable { s in
                if let p = s.pending { box.seq.load(p, keepPosition: s.keepPosition); s.pending = nil }
                if s.stop { box.seq.stop(); s.stop = false }
                for i in 0..<s.hitCount { box.seq.hit(s.hits[i].0, velocity: s.hits[i].1) }
                s.hitCount = 0
                s.anchorHost = host
                s.anchorFrame = box.seq.frame
            }
            box.seq.render(into: out, count: Int(frameCount))
            for b in 1..<buffers.count {
                if let d = buffers[b].mData?.assumingMemoryBound(to: Float.self) { d.update(from: out, count: Int(frameCount)) }
            }
            if box.seq.finished {
                let took: Bool? = box.shared.withLockIfAvailable { s -> Bool in
                    s.finished = true
                    s.playing = false
                    return true
                }
                if took == true { box.seq.finished = false }
            }
            return noErr
        }
    }
}
