import RiddimCore
import SwiftUI

/// A plain metronome with tap tempo, any meter, subdivisions and a gap trainer (bars with the click, bars without).
struct MetronomeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("metro.bpm") private var bpm = 90.0
    @AppStorage("metro.beats") private var beats = 4
    @AppStorage("metro.sub") private var subdivision = 1
    @AppStorage("metro.accent") private var accent = true
    @AppStorage("metro.gap") private var gap = false
    @AppStorage("metro.play") private var playBars = 2
    @AppStorage("metro.mute") private var muteBars = 2
    @State private var playing = false
    @State private var tapTimes: [Date] = []
    @State private var token: UUID?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.rd(20, .heavy)).foregroundStyle(Color.rdTextDim).frame(width: 36, height: 36)
                }
                Spacer()
                Text("Metronome").font(.rd(17, .heavy)).foregroundStyle(.white)
                Spacer()
                Color.clear.frame(width: 36, height: 36)
            }
            .padding(.horizontal, Metrics.gutter).padding(.vertical, 10)

            ScrollView {
                VStack(spacing: 18) {
                    TimelineView(.animation(paused: !playing)) { _ in beatRow }
                        .frame(height: 70)
                        .padding(.top, 10)

                    HStack(spacing: 18) {
                        round("minus") { bpm = max(30, bpm - 1) }
                        VStack(spacing: 0) {
                            Text("\(Int(bpm))").font(.system(size: 76, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                                .contentTransition(.numericText()).monospacedDigit()
                            Text("BPM").font(.rd(13, .heavy)).tracking(1.2).foregroundStyle(Color.rdTextDim)
                        }
                        .frame(minWidth: 150)
                        round("plus") { bpm = min(250, bpm + 1) }
                    }
                    Slider(value: $bpm, in: 30...250, step: 1)
                        .padding(.horizontal, Metrics.gutter)

                    HStack(spacing: 12) {
                        Button { playing ? stop() : start() } label: {
                            Label(playing ? "Stop" : "Start", systemImage: playing ? "stop.fill" : "play.fill")
                        }
                        .buttonStyle(.chunky(playing ? .secondary : .primary))
                        Button { tapTempo() } label: { Label("Tap tempo", systemImage: "hand.tap.fill") }
                            .buttonStyle(.chunky(.secondary))
                    }
                    .padding(.horizontal, Metrics.gutter)

                    Card {
                        VStack(alignment: .leading, spacing: 14) {
                            picker("Beats per bar", values: [2, 3, 4, 5, 6, 7, 9, 12], selection: $beats)
                            picker("Subdivide", values: [1, 2, 3, 4], selection: $subdivision, label: { ["None", "8ths", "Triplets", "16ths"][$0 - 1] })
                            Toggle(isOn: $accent) { Text("Accent beat 1").font(.rd(15, .bold)).foregroundStyle(.white) }
                        }
                    }
                    .padding(.horizontal, Metrics.gutter)

                    Card(fill: gap ? .rdAccentDeep : .rdCard) {
                        VStack(alignment: .leading, spacing: 12) {
                            Toggle(isOn: $gap) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Gap trainer").font(.rd(17, .heavy)).foregroundStyle(.white)
                                    Text("Bars with the click, then bars of silence. Keep counting.").font(.rd(13, .semibold)).foregroundStyle(Color.rdTextDim)
                                }
                            }
                            if gap {
                                picker("Play", values: [1, 2, 4], selection: $playBars, label: { "\($0) bar\($0 > 1 ? "s" : "")" })
                                picker("Silent", values: [1, 2, 4, 8], selection: $muteBars, label: { "\($0) bar\($0 > 1 ? "s" : "")" })
                            }
                        }
                    }
                    .padding(.horizontal, Metrics.gutter)
                }
                .padding(.bottom, 30)
            }
        }
        .screenBackground()
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: gap)
        .onChange(of: settingsKey) { _, _ in if playing { RhythmEngine.shared.swap(arrangement) } }
        .onDisappear { stop() }
    }

    private var settingsKey: String { "\(Int(bpm))-\(beats)-\(subdivision)-\(accent)-\(gap)-\(playBars)-\(muteBars)" }

    private var arrangement: Arrangement {
        Arranger.metronome(bpm: bpm, beats: beats, subdivision: subdivision, accent: accent,
                           play: gap ? playBars : 1, mute: gap ? muteBars : 0, sampleRate: RhythmEngine.shared.sampleRate)
    }

    private var beatRow: some View {
        let (beat, silent) = position()
        return VStack(spacing: 10) {
            HStack(spacing: beats > 7 ? 8 : 14) {
                ForEach(0..<beats, id: \.self) { i in
                    let lit = playing && !silent && i == beat
                    Circle()
                        .fill(lit ? (i == 0 && accent ? Color.white : Color.rdAccent) : Color.rdCardRaised)
                        .frame(width: lit ? 30 : 24, height: lit ? 30 : 24)
                        .animation(.spring(response: 0.15, dampingFraction: 0.6), value: lit)
                }
            }
            Text(silent ? "Silent bar: keep counting" : " ").font(.rd(14, .heavy)).foregroundStyle(Color.rdOrange)
        }
    }

    private func position() -> (Int, Bool) {
        guard playing, let t = RhythmEngine.shared.playhead(), t >= 0 else { return (-1, false) }
        let beat = 60 / bpm
        let bars = gap ? playBars + muteBars : 1
        let total = beat * Double(beats * bars)
        let into = t.truncatingRemainder(dividingBy: total)
        let bar = Int(into / (beat * Double(beats)))
        return (Int(into / beat) % beats, gap && bar >= playBars)
    }

    private func picker<V: Hashable>(_ title: String, values: [V], selection: Binding<V>, label: @escaping (V) -> String = { "\($0)" }) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.rd(12, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Color.rdTextDim)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(values, id: \.self) { v in
                        let on = selection.wrappedValue == v
                        Button { selection.wrappedValue = v; Haptics.tick() } label: {
                            Text(label(v)).font(.rd(15, .heavy)).foregroundStyle(on ? .white : Color.rdTextDim)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(Capsule().fill(on ? Color.rdAccent : Color.rdCardRaised))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func round(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button { action(); Haptics.tick() } label: {
            Image(systemName: icon).font(.rd(22, .heavy)).foregroundStyle(Color.rdAccentLight)
                .frame(width: 56, height: 56).background(Circle().fill(Color.rdCard))
                .overlay(Circle().strokeBorder(Color.rdStroke, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }

    private func tapTempo() {
        let now = Date()
        tapTimes = (tapTimes + [now]).filter { now.timeIntervalSince($0) < 3 }.suffix(5)
        guard tapTimes.count >= 2 else { return }
        let gaps = zip(tapTimes.dropFirst(), tapTimes).map { $0.timeIntervalSince($1) }
        let avg = gaps.reduce(0, +) / Double(gaps.count)
        withAnimation { bpm = min(250, max(30, (60 / avg).rounded())) }
    }

    private func start() {
        token = Music.shared.enter(.tapping)
        RhythmEngine.shared.play(arrangement)
        playing = true
    }

    private func stop() {
        guard playing else { return }
        RhythmEngine.shared.stop()
        Music.shared.leave(token); token = nil
        playing = false
    }
}
