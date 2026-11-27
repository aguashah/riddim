import RiddimCore
import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var ctx
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]
    @Environment(\.scenePhase) private var scenePhase

    private var active: UserProfile? { profiles.first(where: \.isActive) ?? profiles.first }

    var body: some View {
        // The accent colours follow the active player's tier.
        let tier = active?.themeTier ?? .toeTapper
        TierTheme.current = TierTheme.for(tier)
        return Group {
            if let p = active, !p.name.isEmpty {
                if p.hasOnboarded {
                    MainTabs().id(p.persistentModelID).transition(.opacity.combined(with: .scale(scale: 1.04)))
                } else {
                    OnboardingView().id(p.persistentModelID).transition(.opacity)
                }
            } else {
                NameSetupView(existing: active).transition(.opacity)
            }
        }
        .id(tier)
        .tint(.rdAccent)
        .animation(.easeInOut(duration: 0.5), value: stateKey)
        .screenBackground()
        .task {
            let p = ProgressStore.profile(ctx)
            RhythmEngine.shared.calibration = p.calibration
            RhythmEngine.shared.prepare()
            ProgressStore.syncTheme(ctx)
            Music.shared.update()
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { Music.shared.update() } }
    }

    private var stateKey: String {
        guard let p = active else { return "none" }
        return "\(p.name.isEmpty)-\(p.hasOnboarded)-\(p.createdAt.timeIntervalSince1970)"
    }
}

enum AppTab: Hashable { case learn, grooves, me }

struct MainTabs: View {
    @State private var tab: AppTab = Self.initialTab

    static var initialTab: AppTab {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-tabGrooves") || args.contains("-openRhythm") || args.contains("-openMetronome") { return .grooves }
        if args.contains("-tabMe") || args.contains("-openCalibration") { return .me }
        return .learn
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Learn", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill", value: AppTab.learn) { PathView() }
            Tab("Grooves", systemImage: "globe.americas.fill", value: AppTab.grooves) { GroovesView() }
            Tab("Me", systemImage: "person.crop.circle.fill", value: AppTab.me) { MeView() }
        }
        .onChange(of: tab) { Haptics.tick(); SFX.play(.tab) }
    }
}
