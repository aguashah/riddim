import RiddimCore
import SwiftData
import SwiftUI

struct LessonPlayerView: View {
    let lesson: Lesson

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    @State private var scores: [Int] = []
    @State private var reports: [TapReport] = []
    @State private var outcome: LessonOutcome?
    @State private var confirmQuit = false
    @State private var started = false
    @State private var attempt = 0
    @State private var musicToken: UUID?

    private var items: [Item] { lesson.items }

    var body: some View {
        VStack(spacing: 0) {
            if let outcome {
                CelebrationView(outcome: outcome, onContinue: { dismiss() }, onRetry: outcome.passed ? nil : restart)
            } else {
                HStack(spacing: 14) {
                    Button { if started { confirmQuit = true } else { dismiss() } } label: {
                        Image(systemName: "xmark").font(.rd(20, .heavy)).foregroundStyle(Color.rdTextDim).frame(width: 36, height: 36)
                    }
                    ChunkyProgressBar(value: items.isEmpty ? 0 : Double(index) / Double(items.count))
                }
                .padding(.horizontal, Metrics.gutter).padding(.vertical, 10)

                if !started {
                    intro.transition(.opacity)
                } else if index < items.count {
                    itemView(items[index])
                        .id("\(attempt)-\(index)")
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
        }
        .screenBackground()
        .onAppear {
            if musicToken == nil { musicToken = Music.shared.enter(.lesson) }
            #if DEBUG
            if DebugArgs.has("-skipIntro") { started = true }
            if let s = DebugArgs.value("-itemIndex"), let i = Int(s) { started = true; index = min(i, items.count - 1) }
            #endif
        }
        .onDisappear { ProgressStore.syncTheme(ctx); Music.shared.leave(musicToken); musicToken = nil }
        .confirmationDialog("Quit this lesson? Progress in it will be lost.", isPresented: $confirmQuit, titleVisibility: .visible) {
            Button("Quit", role: .destructive) { dismiss() }
            Button("Keep going", role: .cancel) {}
        }
    }

    @ViewBuilder private func itemView(_ item: Item) -> some View {
        switch item {
        case .card(let c):
            InfoCardView(card: c) { advance() }
        case .quiz(let q):
            QuizView(quiz: q) { right in scores.append(right ? 100 : 0); advance() }
        case .tap(let t):
            TapExerciseView(title: t.title, instructions: t.instructions, spec: t.spec) { report in
                scores.append(report.score)
                reports.append(report)
                ProgressStore.log(report, rhythmID: t.spec.rhythmID, skill: t.skill, ctx)
                advance()
            }
        }
    }

    private func advance() {
        if index + 1 < items.count {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { index += 1 }
        } else {
            outcome = ProgressStore.record(lesson: lesson, scores: scores, reports: reports, ctx)
            if outcome?.passed == true { Haptics.success() } else { Haptics.warning() }
        }
    }

    /// The "what this lesson is for" card before the first step.
    private var intro: some View {
        let unit = Curriculum.unit(of: lesson.id)
        let taps = lesson.taps.count
        return VStack(alignment: .leading, spacing: 18) {
            Spacer()
            if let unit {
                Text("Unit \(unit.id) · \(unit.title)").font(.rd(14, .heavy)).textCase(.uppercase).tracking(1)
                    .foregroundStyle(Color.rdAccentLight).rise(0.02)
            } else {
                Text("Practice").font(.rd(14, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Color.rdAccentLight)
            }
            Text(lesson.title).font(.rd(34, .heavy)).foregroundStyle(.white).rise(0.06)
            Card(fill: .rdAccentDeep) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Goal", systemImage: "scope").font(.rd(13, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Color.rdGold)
                    Text(lesson.goal).font(.rd(18, .bold)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                }
            }
            .rise(0.12)
            HStack(spacing: 8) {
                Pill(text: "\(items.count) steps", icon: "list.bullet")
                Pill(text: "\(taps) to play", icon: "hand.tap.fill")
                Pill(text: "~\(lesson.minutes) min", icon: "clock")
            }
            .rise(0.18)
            Label("Pass with \(lesson.passMark)+", systemImage: "flag.checkered").font(.rd(14, .bold)).foregroundStyle(Color.rdTextDim).rise(0.22)
            if let tip = lesson.tip {
                Label(tip, systemImage: "lightbulb.fill").font(.rd(14, .bold)).foregroundStyle(Color.rdAccentLight)
                    .fixedSize(horizontal: false, vertical: true).rise(0.26)
            }
            Spacer(); Spacer()
            Button("Start") {
                SFX.play(.start)
                withAnimation(.easeInOut(duration: 0.25)) { started = true }
            }
            .buttonStyle(.chunky)
            .rise(0.3)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 12)
    }

    private func restart() {
        attempt += 1
        started = true
        outcome = nil
        scores = []
        reports = []
        index = 0
    }
}
