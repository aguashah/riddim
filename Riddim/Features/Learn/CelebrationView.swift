import RiddimCore
import SwiftUI

struct CelebrationView: View {
    let outcome: LessonOutcome
    let onContinue: () -> Void
    /// nil hides "Try again".
    var onRetry: (() -> Void)?
    var isPractice = false

    @State private var shownScore = 0
    @State private var pop = false
    @State private var promotionDismissed = false

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 22) {
                    HeroIcon(symbol: icon, color: outcome.passed ? .rdGold : .rdAccent, size: 104)
                        .scaleEffect(pop ? 1 : 0.4)
                        .padding(.top, 40)

                    VStack(spacing: 8) {
                        Text(headline).font(.rd(32, .heavy)).foregroundStyle(.white).multilineTextAlignment(.center)
                        Text(subline).font(.rd(16, .semibold)).foregroundStyle(Color.rdTextDim).multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .rise(0.15)

                    HStack(spacing: 12) {
                        tile("Score", "\(shownScore)", .rdAccent, "target").rise(0.3)
                        tile("XP", "+\(outcome.xpGained)", .rdGold, "star.fill").rise(0.4)
                        tile("Streak", "\(outcome.streakAfter)", .rdOrange, "flame.fill").rise(0.5)
                    }
                    .padding(.horizontal, Metrics.gutter)

                    if let e = outcome.meanError {
                        banner("metronome.fill", .rdAccentLight, "Average timing: ±\(Int((e * 1000).rounded())) ms",
                               outcome.tendency ?? timingWord(e))
                            .rise(0.55)
                    }
                    if outcome.streakAfter > outcome.streakBefore && outcome.streakAfter > 1 {
                        Text("🔥 \(outcome.streakAfter)-day streak!").font(.rd(18, .heavy)).foregroundStyle(Color.rdOrange).rise(0.6)
                    }
                    if outcome.suggestBreak {
                        banner("cup.and.saucer.fill", .rdAccentLight, "Great session! Time for a break?",
                               "Four lessons in a row. Your timing settles while you rest, so a few minutes off makes the next ones better.")
                    }
                }
                .padding(.bottom, 20)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    if !outcome.passed, let onRetry { Button("Try again", action: onRetry).buttonStyle(.chunky) }
                    Button("Continue", action: onContinue).buttonStyle(.chunky(outcome.passed ? .primary : .secondary))
                }
                .padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
                .background(Color.rdBackground)
            }
            if outcome.passed { ConfettiView() }
            if outcome.promoted && !promotionDismissed {
                PromotionView(from: outcome.rankBefore, to: outcome.rankAfter) {
                    withAnimation(.easeOut(duration: 0.3)) { promotionDismissed = true }
                }
                .transition(.opacity)
                .zIndex(2)
            }
        }
        .onAppear {
            if !outcome.promoted { SFX.play(outcome.passed ? .complete : .fail) }
            if outcome.streakAfter > outcome.streakBefore {
                Task { try? await Task.sleep(for: .milliseconds(1100)); SFX.play(.streak) }
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { pop = true }
            withAnimation(.easeOut(duration: 0.9).delay(0.2)) { shownScore = outcome.average }
        }
    }

    private func timingWord(_ e: Double) -> String {
        switch e {
        case ..<0.025: "Tight as a drum machine."
        case ..<0.045: "Right in the pocket."
        case ..<0.07: "Solid. A little looser than the pros."
        default: "Keep at it: the pocket gets tighter with every lesson."
        }
    }

    private var icon: String {
        if !outcome.passed { return "arrow.clockwise" }
        return outcome.isCheckpoint ? "trophy.fill" : "star.fill"
    }
    private var headline: String {
        if isPractice { return "Session done!" }
        return outcome.passed ? (outcome.isCheckpoint ? "Checkpoint passed!" : "Lesson complete!") : "Almost there"
    }
    private var subline: String {
        if isPractice { return outcome.title }
        if !outcome.passed { return "Score \(outcome.passMark)+ to unlock the next lesson. You got closer than you think." }
        return outcome.isNewBest ? "New best score on this lesson." : "Every beat you keep counts."
    }

    private func banner(_ icon: String, _ color: Color, _ title: String, _ text: String?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.rd(22, .heavy)).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.rd(16, .heavy)).foregroundStyle(.white)
                if let text { Text(text).font(.rd(13, .semibold)).foregroundStyle(Color.rdTextDim).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color.opacity(0.12)))
        .padding(.horizontal, Metrics.gutter)
    }

    private func tile(_ title: String, _ value: String, _ color: Color, _ icon: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.rd(12, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(.black.opacity(0.7))
            HStack(spacing: 4) {
                Image(systemName: icon).font(.rd(18, .heavy))
                Text(value).font(.rd(24, .heavy)).contentTransition(.numericText())
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.rdBackground))
            .padding(.horizontal, 3).padding(.bottom, 3)
        }
        .padding(.top, 6)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(color))
    }
}
