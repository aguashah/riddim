import RiddimCore
import SwiftData
import SwiftUI

/// First run: three swipe pages → your first 16 beats → a timing result with confetti.
struct OnboardingView: View {
    @Environment(\.modelContext) private var ctx
    @State private var page = 0
    @State private var firstTry: TapReport?
    @State private var tapping = false

    private let flags = ["🇨🇺", "🇯🇲", "🇨🇴", "🇧🇷", "🇬🇭", "🇬🇳", "🇳🇬", "🇪🇬", "🇮🇷", "🇹🇷", "🇮🇳", "🇯🇵", "🇨🇳", "🇪🇸", "🇧🇬", "🇮🇪", "🇦🇹", "🇺🇸"]

    var body: some View {
        VStack(spacing: 0) {
            if !tapping && firstTry == nil {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in Capsule().fill(i <= page ? Color.rdAccent : Color.rdCardRaised).frame(height: 6) }
                }
                .padding(.horizontal, Metrics.gutter).padding(.top, 12)
            }
            Group {
                if let r = firstTry { result(r) }
                else if tapping {
                    TapExerciseView(title: "Your first beats", instructions: "Tap the pad with every click.",
                                    spec: TapSpec("pulse", bpm: 84, guide: 4, tolerance: .starter), autoStart: true,
                                    continueLabel: "See my result") { r in
                        withAnimation { firstTry = r; tapping = false }
                    }
                } else {
                    TabView(selection: $page) {
                        welcome.tag(0)
                        howItWorks.tag(1)
                        world.tag(2)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
            }
            .transition(.opacity)
        }
        .screenBackground()
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: page)
    }

    private func next() {
        Haptics.tap()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { page += 1 }
    }

    private func finish() {
        let p = ProgressStore.profile(ctx)
        p.hasOnboarded = true
        try? ctx.save()
    }

    private var welcome: some View {
        VStack(spacing: 26) {
            Spacer()
            HeroIcon(symbol: "waveform", size: 120)
            VStack(spacing: 12) {
                Text("Welcome to Riddim").font(.rd(34, .heavy)).foregroundStyle(.white)
                Text("Learn to keep time like a drummer, with short daily lessons and rhythms from all over the world.")
                    .font(.rd(17, .semibold)).foregroundStyle(Color.rdTextDim).multilineTextAlignment(.center).padding(.horizontal, 28)
            }
            Spacer(); Spacer()
            Button("Let's go", action: next).buttonStyle(.chunky).padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("How it works").font(.rd(32, .heavy)).foregroundStyle(.white)
            row("hand.tap.fill", "Tap the pad", "Tap with the beat as dots reach the line. Riddim measures every tap to the millisecond.")
            row("timer", "Then keep it going", "The music drops out and you carry on alone. That's where your inner clock grows.")
            row("point.topleft.down.to.point.bottomright.curvepath.fill", "Lesson path", "From a simple pulse to clave, tabla talas and flamenco.")
            row("crown.fill", "Ranks", "Climb from Toe Tapper to Riddim Legend. Each rank recolours the app.")
            Spacer(); Spacer()
            Button("Next", action: next).buttonStyle(.chunky).padding(.bottom, 12)
        }
        .padding(.horizontal, Metrics.gutter)
    }

    private var world: some View {
        VStack(spacing: 22) {
            Spacer()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 14) {
                ForEach(Array(flags.enumerated()), id: \.offset) { i, f in
                    Text(f).font(.system(size: 36)).rise(index: i, step: 0.03)
                }
            }
            .padding(.horizontal, 30)
            VStack(spacing: 12) {
                Text("Rhythms of the world").font(.rd(30, .heavy)).foregroundStyle(.white)
                Text("Cuban clave, Jamaican one drop, Colombian cumbia, Ghanaian bells, Persian 6/8, Indian teentaal, Japanese taiko, Bulgarian 7/8 and more.")
                    .font(.rd(16, .semibold)).foregroundStyle(Color.rdTextDim).multilineTextAlignment(.center).padding(.horizontal, 26)
            }
            Spacer(); Spacer()
            VStack(spacing: 10) {
                Button("Try your first beats") { Haptics.tap(); withAnimation { tapping = true } }.buttonStyle(.chunky)
                Button("Skip for now") { finish() }.buttonStyle(.chunky(.secondary))
            }
            .padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
        }
    }

    private func row(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.rd(22, .heavy)).foregroundStyle(.white)
                .frame(width: 50, height: 50).background(Circle().fill(Color.rdAccent))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.rd(18, .heavy)).foregroundStyle(.white)
                Text(text).font(.rd(14, .semibold)).foregroundStyle(Color.rdTextDim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func result(_ r: TapReport) -> some View {
        ZStack {
            VStack(spacing: 22) {
                Spacer()
                HeroIcon(symbol: "metronome.fill", color: .rdGold, size: 104)
                Text(r.hits > 0 ? "±\(Int((r.meanError * 1000).rounded())) ms" : "Let's practise!")
                    .font(.system(size: 54, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text(r.hits > 0 ? "That's how far your taps were from the beat on average. The pros sit around ±15–25 ms. Let's get you there."
                                : "No worries: the first lessons start slow and gentle.")
                    .font(.rd(16, .semibold)).foregroundStyle(Color.rdTextDim).multilineTextAlignment(.center).padding(.horizontal, 30)
                Spacer()
                Button("Start learning") { finish() }.buttonStyle(.chunky).padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
            }
            ConfettiView()
        }
    }
}
