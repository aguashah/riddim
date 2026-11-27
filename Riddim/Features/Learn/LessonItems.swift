import RiddimCore
import SwiftUI

/// Plays a rhythm on a loop while toggled on. Silences the background music while it plays.
struct ListenButton: View {
    let rhythmID: String
    var bpm: Int? = nil
    var compact = false
    @State private var playing = false
    @State private var token: UUID?

    var body: some View {
        Button {
            playing ? stop() : play()
        } label: {
            Label(playing ? "Stop" : "Listen", systemImage: playing ? "stop.fill" : "speaker.wave.2.fill")
        }
        .buttonStyle(.chunky(.secondary, height: compact ? 44 : 50, fullWidth: !compact))
        .onDisappear { if playing { stop() } }
    }

    private func play() {
        guard let r = Library.rhythm(rhythmID) else { return }
        token = Music.shared.enter(.tapping)
        RhythmEngine.shared.play(Arranger.loop(r, bpm: Double(bpm ?? r.bpm), click: false, sampleRate: RhythmEngine.shared.sampleRate))
        playing = true
    }

    private func stop() {
        RhythmEngine.shared.stop()
        Music.shared.leave(token); token = nil
        playing = false
    }
}

/// A reading card. Paragraphs float in one after another.
struct InfoCardView: View {
    let card: InfoCard
    let onNext: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(card.title).font(.rd(30, .heavy)).foregroundStyle(.white).rise(0.02)
                    if let id = card.listen, let r = Library.rhythm(id) {
                        HStack(spacing: 8) {
                            Pill(text: r.origin, icon: "mappin.and.ellipse")
                            Pill(text: r.meter, icon: "music.note")
                        }
                        .rise(0.06)
                        Necklace(rhythm: r, size: 200).frame(maxWidth: .infinity).rise(0.1)
                    }
                    let paragraphs = card.body.components(separatedBy: "\n\n")
                    ForEach(Array(paragraphs.enumerated()), id: \.offset) { i, p in
                        Text(styled(p)).font(.rd(18, .semibold)).foregroundStyle(.white.opacity(0.92))
                            .fixedSize(horizontal: false, vertical: true)
                            .rise(index: i, step: 0.08, base: 0.14)
                    }
                }
                .padding(.top, 12)
            }
            if let id = card.listen { ListenButton(rhythmID: id) }
            Button("Continue", action: onNext).buttonStyle(.chunky)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 12)
    }

    /// "Did you know?" and "Count:" lead-ins in the accent colour.
    private func styled(_ p: String) -> AttributedString {
        var s = AttributedString(p)
        for lead in ["Did you know?", "Count:", "You'll tap"] {
            if let r = s.range(of: lead) { s[r].foregroundColor = .rdAccentLight }
        }
        return s
    }
}

/// A multiple-choice question. Wrong answers show the right one; you always move on.
struct QuizView: View {
    let quiz: Quiz
    let onDone: (Bool) -> Void
    @State private var picked: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Quick question").font(.rd(13, .heavy)).textCase(.uppercase).tracking(1.2).foregroundStyle(Color.rdAccentLight)
                .padding(.top, 20)
            Text(quiz.question).font(.rd(26, .heavy)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true).rise(0.03)
            if let l = quiz.listen { ListenButton(rhythmID: l, compact: true) }
            ForEach(Array(quiz.options.enumerated()), id: \.offset) { i, o in
                Button {
                    guard picked == nil else { return }
                    picked = i
                    if i == quiz.answer { SFX.play(.correct); Haptics.success() } else { SFX.play(.wrong); Haptics.error() }
                } label: {
                    HStack {
                        Text(o).font(.rd(17, .bold)).foregroundStyle(.white).multilineTextAlignment(.leading)
                        Spacer()
                        if picked != nil, i == quiz.answer { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.rdGreen) }
                        else if picked == i { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.rdRed) }
                    }
                    .font(.rd(22, .heavy))
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(fill(i))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(border(i), lineWidth: 2)))
                }
                .buttonStyle(.plain)
                .rise(index: i, step: 0.06, base: 0.08)
            }
            Spacer()
            if let p = picked {
                Text(p == quiz.answer ? "Correct!" : "The answer: \(quiz.options[quiz.answer])")
                    .font(.rd(17, .heavy)).foregroundStyle(p == quiz.answer ? Color.rdGreen : Color.rdOrange)
                    .transition(.opacity)
                Button("Continue") { onDone(p == quiz.answer) }.buttonStyle(.chunky(p == quiz.answer ? .primary : .secondary))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: picked)
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 12)
    }

    private func fill(_ i: Int) -> Color {
        guard let p = picked else { return .rdCard }
        if i == quiz.answer { return Color.rdGreen.opacity(0.18) }
        return p == i ? Color.rdRed.opacity(0.18) : .rdCard
    }
    private func border(_ i: Int) -> Color {
        guard let p = picked else { return .rdStroke }
        if i == quiz.answer { return .rdGreen }
        return p == i ? .rdRed : .rdStroke
    }
}
