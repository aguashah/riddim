import QuartzCore
import RiddimCore
import SwiftData
import SwiftUI

/// Tap along to 16 clicks. The median offset becomes the correction applied to every future tap.
struct CalibrationView: View {
    let onDone: () -> Void
    @Environment(\.modelContext) private var ctx

    private enum Phase { case intro, running, result(Double?) }
    @State private var phase: Phase = .intro
    @State private var arrangement: Arrangement?
    @State private var taps: [Double] = []
    @State private var token: UUID?
    @State private var beat = -1

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onDone) {
                    Image(systemName: "xmark").font(.rd(20, .heavy)).foregroundStyle(Color.rdTextDim).frame(width: 36, height: 36)
                }
                Spacer()
            }
            .padding(.horizontal, Metrics.gutter).padding(.vertical, 10)
            switch phase {
            case .intro: intro
            case .running: running
            case .result(let r): result(r)
            }
        }
        .screenBackground()
        .onAppear { token = Music.shared.enter(.tapping) }
        .onDisappear { RhythmEngine.shared.stop(); Music.shared.leave(token) }
    }

    private var intro: some View {
        VStack(spacing: 22) {
            Spacer()
            HeroIcon(symbol: "dial.medium.fill", size: 110)
            Text("Calibrate your taps").font(.rd(30, .heavy)).foregroundStyle(.white)
            Text("Use the speaker or headphones you'll practise with. Tap the pad exactly with each click, 16 times. Don't anticipate, just tap with the sound.")
                .font(.rd(16, .semibold)).foregroundStyle(Color.rdTextDim).multilineTextAlignment(.center).padding(.horizontal, 28)
            if AudioSession.isBluetooth {
                Label("Bluetooth detected: expect a big correction (150–250 ms is normal).", systemImage: "headphones")
                    .font(.rd(13, .bold)).foregroundStyle(Color.rdOrange).padding(.horizontal, 28)
            }
            Spacer(); Spacer()
            Button("Start") { start() }.buttonStyle(.chunky).padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
        }
    }

    private var running: some View {
        TimelineView(.animation) { _ in
            let n = count()
            VStack(spacing: 24) {
                Text(n < 0 ? "Get ready" : "\(min(16, n + 1)) / 16").font(.rd(34, .heavy)).foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .padding(.top, 40)
                Text("Tap with every click").font(.rd(15, .bold)).foregroundStyle(Color.rdTextDim)
                Spacer()
                TapPad(size: 260) { ts in
                    // Raw time: undo the current correction so the new one is measured from scratch.
                    if let t = RhythmEngine.shared.time(ofTouch: ts) { taps.append(t + RhythmEngine.shared.calibration) }
                }
                .padding(.bottom, 30)
            }
            .frame(maxWidth: .infinity)
        }
        .task {
            while true {
                try? await Task.sleep(for: .milliseconds(60))
                guard let a = arrangement else { continue }
                if RhythmEngine.shared.isFinished || (RhythmEngine.shared.playhead() ?? 0) > a.duration + 0.2 { finish(); return }
            }
        }
    }

    private func count() -> Int {
        guard let a = arrangement, let t = RhythmEngine.shared.playhead() else { return -1 }
        return a.targets.lastIndex { $0.time - 0.1 <= t } ?? -1
    }

    private func result(_ offset: Double?) -> some View {
        VStack(spacing: 20) {
            Spacer()
            if let o = offset {
                HeroIcon(symbol: "checkmark", color: .rdGreen, size: 100)
                Text("\(Int((o * 1000).rounded())) ms").font(.system(size: 60, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text(o > 0 ? "Your taps arrive \(Int((o * 1000).rounded())) ms after the click. Riddim will correct for that from now on."
                           : "Your taps land \(Int((-o * 1000).rounded())) ms before the click. Riddim will correct for that from now on.")
                    .font(.rd(16, .semibold)).foregroundStyle(Color.rdTextDim).multilineTextAlignment(.center).padding(.horizontal, 30)
            } else {
                HeroIcon(symbol: "questionmark", color: .rdOrange, size: 100)
                Text("Not enough taps").font(.rd(28, .heavy)).foregroundStyle(.white)
                Text("Try again and tap along with every click.").font(.rd(16, .semibold)).foregroundStyle(Color.rdTextDim)
            }
            Spacer()
            VStack(spacing: 10) {
                if offset != nil { Button("Done", action: onDone).buttonStyle(.chunky) }
                Button("Try again") { start() }.buttonStyle(.chunky(offset == nil ? .primary : .secondary))
            }
            .padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
        }
    }

    private func start() {
        // 4 count-in beats, then 16 clicks to tap.
        guard let a = Arranger.exercise(TapSpec("pulse", bpm: 92, guide: 4, lane: false, tolerance: .starter),
                                        sampleRate: RhythmEngine.shared.sampleRate) else { return }
        arrangement = a
        taps = []
        phase = .running
        RhythmEngine.shared.play(a)
    }

    private func finish() {
        guard let a = arrangement else { return }
        RhythmEngine.shared.stop()
        let off = TimingScorer.calibration(targets: a.targets.map(\.time), taps: taps)
        if let off {
            ProgressStore.setCalibration(off, ctx)
            SFX.play(.correct); Haptics.success()
        } else {
            SFX.play(.wrong)
        }
        phase = .result(off)
    }
}
