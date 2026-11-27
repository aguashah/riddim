import RiddimCore
import SwiftData
import SwiftUI

/// The vertical lesson path.
struct PathView: View {
    @Environment(\.modelContext) private var ctx
    @Query private var profiles: [UserProfile]
    private var user: UserProfile? { profiles.first(where: \.isActive) ?? profiles.first }
    private var records: [LessonRecord] { user?.records ?? [] }

    @State private var playing: Lesson?
    @State private var showCalibration = false

    private var passed: Set<String> { Set(records.filter(\.passed).map(\.lessonID)) }
    private var currentLessonID: String? {
        Curriculum.allLessons.first { !passed.contains($0.id) && Curriculum.isUnlocked($0.id, passed: passed) }?.id
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 22) {
                    if let u = user, !u.calibrated, passed.count >= 2 { calibrateBanner.rise(0.05) }
                    if let u = user, let weak = Curriculum.weakSpots(averages: u.skills, passed: passed), passed.count >= 6 {
                        weakCard(weak, u).rise(0.08)
                    }
                    ForEach(Curriculum.units) { unit in unitSection(unit) }
                    Text("More rhythms of the world coming soon").font(.rd(14, .bold)).foregroundStyle(Color.rdTextFaint)
                        .padding(.vertical, 30)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 8)
            }
            .safeAreaInset(edge: .top) { topBar(user) }
            .onAppear {
                #if DEBUG
                if let id = DebugArgs.value("-openLesson"), playing == nil { playing = Curriculum.lesson(id: id) }
                #endif
                if let id = currentLessonID {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { withAnimation { proxy.scrollTo(id, anchor: .center) } }
                }
            }
        }
        .screenBackground()
        .fullScreenCover(item: $playing) { lesson in LessonPlayerView(lesson: lesson) }
        .fullScreenCover(isPresented: $showCalibration) { CalibrationView { showCalibration = false } }
    }

    private func topBar(_ p: UserProfile?) -> some View {
        HStack(spacing: 14) {
            if let p { ProfileButton(profile: p) }
            if let p { RankChip(rank: p.rank) }
            Spacer()
            StatBadge(icon: "flame.fill", value: "\(p?.currentStreak ?? 0)", color: (p?.practisedToday ?? false) ? .rdOrange : .rdTextFaint)
            StatBadge(icon: "star.fill", value: "\(p?.xp ?? 0)", color: .rdGold, unit: "XP")
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.vertical, 10)
        .background(Color.rdBackground.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { Rectangle().fill(Color.rdStroke).frame(height: 1) }
    }

    private var calibrateBanner: some View {
        Card(fill: .rdAccentDeep) {
            VStack(alignment: .leading, spacing: 12) {
                Label("Calibrate your taps", systemImage: "dial.medium.fill").font(.rd(20, .heavy)).foregroundStyle(.white)
                Text("Every phone and pair of headphones has a tiny delay. Tap along to 16 clicks once and Riddim corrects for it.")
                    .font(.rd(15, .semibold)).foregroundStyle(Color.rdTextDim).fixedSize(horizontal: false, vertical: true)
                Button("Calibrate") { showCalibration = true }.buttonStyle(.chunky(.primary, height: 48))
            }
        }
    }

    private func weakCard(_ lesson: Lesson, _ u: UserProfile) -> some View {
        Button { playing = lesson; Haptics.tap() } label: {
            HStack(spacing: 14) {
                Image(systemName: "scope").font(.rd(24, .heavy)).foregroundStyle(Color.rdGold)
                    .frame(width: 52, height: 52).background(Circle().fill(Color.rdGold.opacity(0.15)))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Practice weak spots").font(.rd(17, .heavy)).foregroundStyle(.white)
                    Text(lesson.goal).font(.rd(13, .semibold)).foregroundStyle(Color.rdTextDim).multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.rd(14, .heavy)).foregroundStyle(Color.rdTextFaint)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(Color.rdCard)
                .overlay(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).strokeBorder(Color.rdStroke, lineWidth: 1.5)))
        }
        .buttonStyle(.plain)
    }

    private func unitSection(_ unit: LessonUnit) -> some View {
        let unlocked = unit.lessons.contains { Curriculum.isUnlocked($0.id, passed: passed) }
        return VStack(spacing: 26) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Unit \(unit.id)").font(.rd(13, .heavy)).textCase(.uppercase).tracking(1.2).foregroundStyle(.white.opacity(0.75))
                    Text(unit.title).font(.rd(24, .heavy)).foregroundStyle(.white)
                    Text(unit.subtitle).font(.rd(14, .semibold)).foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                Image(systemName: unit.symbol).font(.system(size: 34, weight: .heavy)).foregroundStyle(.white.opacity(0.9))
            }
            .padding(18)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(unlocked ? Color.rdAccentDark : Color.rdStroke).offset(y: 5)
                    RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(unlocked ? Color.rdAccent : Color.rdCardRaised)
                }
            )
            .padding(.bottom, 5)
            .rise(0.05)

            ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { i, lesson in
                LessonNode(lesson: lesson, state: state(of: lesson),
                           best: records.first { $0.lessonID == lesson.id }?.bestScore) { playing = lesson }
                    .offset(x: zigzag(i))
                    .rise(index: i, step: 0.06, base: 0.1)
                    .id(lesson.id)
            }
        }
    }

    private func state(of lesson: Lesson) -> LessonNode.NodeState {
        if passed.contains(lesson.id) { return .done }
        if lesson.id == currentLessonID { return .current }
        return Curriculum.isUnlocked(lesson.id, passed: passed) ? .open : .locked
    }

    private func zigzag(_ i: Int) -> CGFloat { [0, 60, 0, -60][i % 4] }
}

struct LessonNode: View {
    enum NodeState { case locked, open, current, done }
    let lesson: Lesson
    let state: NodeState
    let best: Int?
    let action: () -> Void
    @State private var bounce = false

    var body: some View {
        VStack(spacing: 8) {
            if state == .current {
                Text("Start")
                    .font(.rd(15, .heavy)).textCase(.uppercase).foregroundStyle(Color.rdAccent)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.white))
                    .offset(y: bounce ? -4 : 2)
                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: bounce)
                    .onAppear { bounce = true }
            }
            Button(action: action) {
                Image(systemName: symbol).font(.system(size: 30, weight: .heavy, design: .rounded))
            }
            .buttonStyle(NodeStyle(face: face, lip: lip, iconColor: iconColor, size: lesson.isCheckpoint ? 86 : 76))
            .disabled(state == .locked)
            .overlay {
                if state == .current {
                    Circle().strokeBorder(Color.rdAccent.opacity(0.35), lineWidth: 7)
                        .frame(width: 104, height: 104).offset(y: 2).allowsHitTesting(false)
                }
            }
            Text(lesson.title).font(.rd(14, .heavy)).foregroundStyle(state == .locked ? Color.rdTextFaint : .white)
            if let best, state == .done {
                Text("Best \(best)").font(.rd(12, .bold)).foregroundStyle(Color.rdGold)
            }
        }
    }

    private var symbol: String {
        switch state {
        case .locked: "lock.fill"
        case .done: lesson.isCheckpoint ? "trophy.fill" : "checkmark"
        case .open, .current: lesson.isCheckpoint ? "trophy.fill" : lesson.symbol
        }
    }
    private var face: Color {
        switch state {
        case .locked: .rdCardRaised
        case .done: lesson.isCheckpoint ? .rdGold : .rdAccent
        case .open, .current: .rdAccent
        }
    }
    private var lip: Color {
        switch state {
        case .locked: .rdStroke
        case .done: lesson.isCheckpoint ? .rdGoldDark : .rdAccentDark
        case .open, .current: .rdAccentDark
        }
    }
    private var iconColor: Color {
        switch state {
        case .locked: .rdTextFaint
        case .done: lesson.isCheckpoint ? .black : .white
        default: .white
        }
    }
}

private struct NodeStyle: ButtonStyle {
    let face: Color, lip: Color, iconColor: Color, size: CGFloat
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        ZStack {
            Ellipse().fill(lip).frame(width: size, height: size * 0.92).offset(y: 7)
            Ellipse().fill(face).frame(width: size, height: size * 0.92).offset(y: pressed ? 7 : 0)
                .overlay(Ellipse().fill(.white.opacity(0.16)).frame(width: size * 0.55, height: size * 0.22)
                    .offset(x: -size * 0.08, y: -size * 0.26 + (pressed ? 7 : 0)))
            configuration.label.foregroundStyle(iconColor).offset(y: pressed ? 7 : 0)
        }
        .frame(width: size, height: size + 7)
        .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
        .onChange(of: pressed) { _, now in if now { Haptics.tap(); SFX.play(.tap) } }
    }
}
