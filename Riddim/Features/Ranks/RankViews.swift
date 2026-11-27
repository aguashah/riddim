import SwiftUI
import RiddimCore

/// Big rank card with progress to the next division. Tap for the full ladder.
struct RankCard: View {
    let rank: Rank
    @State private var showLadder = false

    var body: some View {
        Button { showLadder = true; Haptics.tap() } label: {
            HStack(spacing: 10) {
                TierBadge(rank: rank, size: 74)
                    .frame(width: 104, height: 96)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Rank").font(.rd(11, .heavy)).textCase(.uppercase).tracking(0.8).foregroundStyle(Color.rdTextDim)
                    RankTitle(rank: rank, size: 22)
                    ChunkyProgressBar(value: rank.progress, color: TierTheme.for(rank.tier).primary)
                    Text(nextText).font(.rd(12, .semibold)).foregroundStyle(Color.rdTextDim)
                }
                Image(systemName: "chevron.right").font(.rd(14, .heavy)).foregroundStyle(Color.rdTextFaint)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(TierTheme.for(rank.tier).deep)
                .overlay(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                    .strokeBorder(TierTheme.for(rank.tier).primary.opacity(0.5), lineWidth: 2)))
        }
        .buttonStyle(.plain)
        #if DEBUG
        .onAppear { if DebugArgs.has("-openRanks") { showLadder = true } }
        #endif
        .sheet(isPresented: $showLadder) {
            RankLadderView(current: rank)
                .presentationDetents([.large])
                .presentationBackground(Color.rdBackground)
        }
    }

    private var nextText: String {
        guard let need = rank.xpToNext else { return "The very top. Keep the riddim alive." }
        return "\(need) XP to \(Rank.forXP(rank.xp + need).title)"
    }
}

/// Rank name; the top tier gets aurora text.
struct RankTitle: View {
    let rank: Rank
    var size: CGFloat = 22
    /// Show just the tier name (no division), e.g. in the ladder.
    var tierOnly = false

    var body: some View {
        let text = tierOnly ? rank.tier.name : rank.title
        if rank.tier == .legend {
            Text(text).font(.rd(size, .heavy))
                .foregroundStyle(LinearGradient(colors: TierTheme.aurora, startPoint: .leading, endPoint: .trailing))
        } else {
            Text(text).font(.rd(size, .heavy)).foregroundStyle(.white)
        }
    }
}

/// Every tier from Land Lubber to Beaked Whale, with your spot marked.
struct RankLadderView: View {
    let current: Rank

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Ranks").font(.rd(28, .heavy)).foregroundStyle(.white).padding(.top, 22)
                Text("Earn XP in lessons and practice. Start by tapping your toe, finish able to keep any riddim on Earth. Each rank recolours the app.")
                    .font(.rd(14, .semibold)).foregroundStyle(Color.rdTextDim)
                ForEach(Tier.allCases.reversed(), id: \.self) { t in row(t) }
            }
            .padding(.horizontal, Metrics.gutter).padding(.bottom, 30)
        }
    }

    private func row(_ t: Tier) -> some View {
        let reached = t <= current.tier
        let theme = TierTheme.for(t)
        let shown = t == current.tier ? current : Rank.forXP(t.minXP)
        return HStack(spacing: 8) {
            TierBadge(rank: shown, size: 52, animated: reached)
                .frame(width: 80, height: 68)
                .saturation(reached ? 1 : 0.15)
                .opacity(reached ? 1 : 0.55)
            VStack(alignment: .leading, spacing: 5) {
                RankTitle(rank: Rank.forXP(t.minXP), size: 18, tierOnly: true)
                    .opacity(reached ? 1 : 0.6)
                Text(t.fact).font(.rd(12, .semibold)).foregroundStyle(Color.rdTextDim)
                    .fixedSize(horizontal: false, vertical: true)
                if t.hasDivisions {
                    HStack(spacing: 5) {
                        ForEach(1...3, id: \.self) { d in divisionChip(t, d) }
                    }
                } else {
                    Text("From \(t.minXP) XP · the top").font(.rd(12, .semibold)).foregroundStyle(Color.rdTextDim)
                }
            }
            Spacer()
            if t == current.tier {
                Text("You").font(.rd(12, .heavy)).textCase(.uppercase).foregroundStyle(.black)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(theme.light))
            } else if !reached {
                Image(systemName: "lock.fill").foregroundStyle(Color.rdTextFaint)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(t == current.tier ? theme.deep : Color.rdCard))
    }
}

extension RankLadderView {
    /// "II · 150" chip: filled once you've reached that division.
    fileprivate func divisionChip(_ t: Tier, _ d: Int) -> some View {
        let xp = t.divisionXP(d)
        let reached = current.xp >= xp
        let isCurrent = t == current.tier && d == current.division
        let theme = TierTheme.for(t)
        return VStack(spacing: 0) {
            Text(["I", "II", "III"][d - 1]).font(.rd(11, .heavy))
            Text("\(xp)").font(.rd(9, .bold)).opacity(0.8)
        }
        .foregroundStyle(reached ? Color.black : Color.rdTextDim)
        .frame(width: 40, height: 30)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(reached ? theme.light : Color.rdCardRaised))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(.white, lineWidth: isCurrent ? 2 : 0))
    }
}

/// Full-screen "rank up" moment after a lesson.
struct PromotionView: View {
    let from: Rank
    let to: Rank
    let onDone: () -> Void
    @State private var show = false

    var body: some View {
        let theme = TierTheme.for(to.tier)
        let newTier = to.tier > from.tier
        ZStack {
            Color.black.opacity(0.94).ignoresSafeArea()
            RadialGradient(colors: [theme.primary.opacity(0.6), .clear], center: .center, startRadius: 10, endRadius: 380)
                .ignoresSafeArea()
                .opacity(show ? 1 : 0)
            VStack(spacing: 20) {
                Spacer()
                Text(newTier ? "New rank!" : "Ranked up!")
                    .font(.rd(18, .heavy)).textCase(.uppercase).tracking(2).foregroundStyle(theme.light)
                TierBadge(rank: to, size: 170)
                    .scaleEffect(show ? 1 : 0.2)
                    .rotationEffect(.degrees(show ? 0 : -25))
                RankTitle(rank: to, size: 36)
                Text(newTier ? "New colours unlocked: the app switches to \(to.tier.name) when you're back on the path."
                             : "\(from.title) → \(to.title)")
                    .font(.rd(15, .semibold)).foregroundStyle(Color.rdTextDim)
                    .multilineTextAlignment(.center).padding(.horizontal, 30)
                Spacer()
                Button(action: onDone) {
                    Text("Nice!").font(.rd(18, .heavy)).textCase(.uppercase).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 56)
                        .background(
                            ZStack {
                                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(theme.dark).offset(y: Metrics.lip)
                                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(theme.primary)
                            }
                        )
                }
                .buttonStyle(.plain)
                .padding(.horizontal, Metrics.gutter).padding(.bottom, 16)
            }
            if newTier { ConfettiView() }
        }
        .onAppear {
            Haptics.success()
            SFX.play(.rankUp)
            withAnimation(.spring(response: 0.6, dampingFraction: 0.55)) { show = true }
        }
    }
}
