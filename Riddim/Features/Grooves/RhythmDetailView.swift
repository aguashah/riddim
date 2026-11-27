import RiddimCore
import SwiftData
import SwiftUI

/// One rhythm: watch it go round, change the tempo, mute parts, learn where it comes from, and tap along for XP.
struct RhythmDetailView: View {
    let rhythm: Rhythm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var ctx

    @State private var bpm: Double
    @State private var playing = false
    @State private var muted: Set<Int> = []
    @State private var click = false
    @State private var tapAlong = false
    @State private var outcome: LessonOutcome?
    @State private var token: UUID?

    init(rhythm: Rhythm) {
        self.rhythm = rhythm
        _bpm = State(initialValue: Double(rhythm.bpm))
    }

    var body: some View {
        ZStack {
            if let outcome {
                CelebrationView(outcome: outcome, onContinue: { self.outcome = nil }, isPractice: true)
                    .transition(.opacity)
            } else if tapAlong {
                VStack(spacing: 0) {
                    closeBar { tapAlong = false }
                    TapExerciseView(title: "Tap along: \(rhythm.name)",
                                    instructions: "Tap \(rhythm.tapName). Four cycles with the dots, then two on your own.",
                                    spec: TapSpec(rhythm.id, bpm: Int(bpm), guide: 4, solo: 2, tolerance: .normal),
                                    continueLabel: "Save") { report in
                        outcome = ProgressStore.recordPractice(rhythm: rhythm, report: report, ctx)
                        tapAlong = false
                    }
                }
                .transition(.opacity)
            } else {
                detail.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: tapAlong)
        .screenBackground()
        .onAppear { token = Music.shared.enter(.lesson) }
        .onDisappear { stop(); Music.shared.leave(token); token = nil }
    }

    private func closeBar(_ action: @escaping () -> Void) -> some View {
        HStack {
            Button(action: action) {
                Image(systemName: "xmark").font(.rd(20, .heavy)).foregroundStyle(Color.rdTextDim).frame(width: 36, height: 36)
            }
            Spacer()
        }
        .padding(.horizontal, Metrics.gutter).padding(.vertical, 10)
    }

    private var detail: some View {
        VStack(spacing: 0) {
            closeBar { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(rhythm.flag).font(.system(size: 34))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rhythm.name).font(.rd(30, .heavy)).foregroundStyle(.white)
                            Text("\(rhythm.origin) · \(rhythm.meter)").font(.rd(14, .bold)).foregroundStyle(Color.rdTextDim)
                        }
                    }
                    .rise(0.02)

                    TimelineView(.animation(paused: !playing)) { _ in
                        Necklace(rhythm: rhythm, size: 280, phase: playing ? phase() : nil, muted: muted)
                    }
                    .frame(maxWidth: .infinity)
                    .rise(0.08)

                    HStack(spacing: 12) {
                        Button { playing ? stop() : play() } label: {
                            Label(playing ? "Stop" : "Play", systemImage: playing ? "stop.fill" : "play.fill")
                        }
                        .buttonStyle(.chunky(playing ? .secondary : .primary))
                        Button { stop(); tapAlong = true } label: { Label("Tap along", systemImage: "hand.tap.fill") }
                            .buttonStyle(.chunky(.gold))
                    }
                    .rise(0.12)

                    tempo.rise(0.16)
                    parts.rise(0.2)

                    infoCard("About", rhythm.about).rise(0.24)
                    infoCard("Count it", rhythm.counting).rise(0.28)
                    infoCard("Did you know?", rhythm.fact).rise(0.32)
                    if rhythm.simplified {
                        Text("This is one common teaching version. Real players vary it, and regions have their own takes.")
                            .font(.rd(12, .semibold)).foregroundStyle(Color.rdTextFaint)
                    }
                }
                .padding(.horizontal, Metrics.gutter).padding(.bottom, 30)
            }
        }
    }

    private var tempo: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Tempo").font(.rd(13, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Color.rdTextDim)
                    Spacer()
                    Text("\(Int(bpm)) BPM").font(.rd(20, .heavy)).foregroundStyle(.white).contentTransition(.numericText()).monospacedDigit()
                }
                HStack(spacing: 12) {
                    stepper("minus") { bpm = max(Double(rhythm.bpmRange.lowerBound), bpm - 2) }
                    Slider(value: $bpm, in: Double(rhythm.bpmRange.lowerBound)...Double(rhythm.bpmRange.upperBound), step: 1)
                    stepper("plus") { bpm = min(Double(rhythm.bpmRange.upperBound), bpm + 2) }
                }
                .onChange(of: bpm) { _, _ in if playing { swapLoop() } }
                Toggle(isOn: $click) { Text("Click on the beats").font(.rd(15, .bold)).foregroundStyle(.white) }
                    .onChange(of: click) { _, _ in if playing { swapLoop() } }
            }
        }
    }

    private func stepper(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button { action(); Haptics.tick() } label: {
            Image(systemName: icon).font(.rd(16, .heavy)).foregroundStyle(Color.rdAccentLight)
                .frame(width: 40, height: 40).background(Circle().fill(Color.rdCardRaised))
        }
        .buttonStyle(.plain)
    }

    private var parts: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Parts · tap to mute")
            FlowRow(spacing: 8) {
                ForEach(Array(rhythm.tracks.enumerated()), id: \.offset) { i, t in
                    let on = !muted.contains(i)
                    Button {
                        if on { muted.insert(i) } else { muted.remove(i) }
                        Haptics.tick()
                        if playing { swapLoop() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: on ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            Text(t.label)
                            if rhythm.tapTracks.contains(i) { Image(systemName: "hand.tap.fill").foregroundStyle(Color.rdGold) }
                        }
                        .font(.rd(14, .heavy))
                        .foregroundStyle(on ? .white : Color.rdTextFaint)
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(Capsule().fill(on ? Color.rdAccent.opacity(0.25) : Color.rdCard))
                        .overlay(Capsule().strokeBorder(on ? Color.rdAccent : Color.rdStroke, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func infoCard(_ title: String, _ text: String) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.rd(12, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Color.rdAccentLight)
                Text(text).font(.rd(16, .semibold)).foregroundStyle(.white.opacity(0.92)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Playback

    private var loop: Arrangement {
        Arranger.loop(rhythm, bpm: bpm, muted: muted, click: click, sampleRate: RhythmEngine.shared.sampleRate)
    }

    private func play() {
        RhythmEngine.shared.play(loop)
        playing = true
        Music.shared.leave(token); token = Music.shared.enter(.tapping)
    }

    private func swapLoop() { RhythmEngine.shared.swap(loop) }

    private func stop() {
        guard playing else { return }
        RhythmEngine.shared.stop()
        playing = false
        Music.shared.leave(token); token = Music.shared.enter(.lesson)
    }

    private func phase() -> Double {
        guard let t = RhythmEngine.shared.playhead() else { return 0 }
        let cycle = Double(rhythm.steps) * rhythm.stepSeconds(bpm: bpm)
        let p = t.truncatingRemainder(dividingBy: cycle) / cycle
        return p < 0 ? p + 1 : p
    }
}

/// Wraps children onto new lines like text.
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += size.width + spacing; rowH = max(rowH, size.height); maxX = max(maxX, x)
        }
        return CGSize(width: min(width, maxX), height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing; rowH = max(rowH, size.height)
        }
    }
}
