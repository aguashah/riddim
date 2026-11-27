import Charts
import RiddimCore
import SwiftData
import SwiftUI

/// Your rank, timing, skills, calibration and settings.
struct MeView: View {
    @Environment(\.modelContext) private var ctx
    @Query private var profiles: [UserProfile]
    private var user: UserProfile? { profiles.first(where: \.isActive) ?? profiles.first }

    @AppStorage("music") private var music = true
    @AppStorage("sfx") private var sfx = true
    @AppStorage("haptics") private var haptics = true
    @AppStorage("padHaptics") private var padHaptics = true
    @AppStorage("tapSound") private var tapSound = true
    @State private var confirmReset = false
    @State private var showCalibration = false

    var body: some View {
        ScrollView {
            if let u = user {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        ProfileButton(profile: u)
                        Text(u.name).font(.rd(28, .heavy)).foregroundStyle(.white)
                        Spacer()
                    }
                    RankCard(rank: u.rank).rise(0.03)
                    timingCard(u).rise(0.09)
                    stats(u).rise(0.15)
                    if !u.skills.isEmpty {
                        SectionTitle(text: "Skills").padding(.top, 6)
                        skills(u).rise(0.2)
                    }
                    SectionTitle(text: "Timing").padding(.top, 6)
                    calibrationRow(u).rise(0.24)
                    SectionTitle(text: "Settings").padding(.top, 6)
                    settings
                }
                .padding(.horizontal, Metrics.gutter).padding(.vertical, 12)
            }
        }
        .screenBackground()
        .fullScreenCover(isPresented: $showCalibration) { CalibrationView { showCalibration = false } }
        .onAppear {
            #if DEBUG
            if DebugArgs.has("-openCalibration") { showCalibration = true }
            #endif
        }
        .confirmationDialog("Reset all progress for \(user?.name ?? "")? Lessons, XP, timing history and streak are removed. This can't be undone.",
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset progress", role: .destructive) { ProgressStore.resetProgress(ctx) }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: music) { _, _ in Music.shared.update() }
    }

    private func timingCard(_ u: UserProfile) -> some View {
        let logs = u.logs
        let recent = Array(logs.suffix(10))
        let err = recent.isEmpty ? nil : recent.map(\.meanError).reduce(0, +) / Double(recent.count)
        let off = recent.isEmpty ? 0 : recent.map(\.meanOffset).reduce(0, +) / Double(recent.count)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your timing").font(.rd(12, .heavy)).textCase(.uppercase).tracking(1).foregroundStyle(Color.rdTextDim)
                        Text(err.map { "±\(Int(($0 * 1000).rounded())) ms" } ?? "–").font(.system(size: 40, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white).monospacedDigit()
                    }
                    Spacer()
                    if err != nil {
                        Text(abs(off) < 0.012 ? "Right on the beat" : (off < 0 ? "Slightly ahead\n(you rush a bit)" : "Slightly behind\n(laid back)"))
                            .font(.rd(13, .bold)).foregroundStyle(Color.rdAccentLight).multilineTextAlignment(.trailing)
                    }
                }
                if logs.count >= 3 {
                    Chart {
                        ForEach(Array(logs.suffix(40).enumerated()), id: \.offset) { i, l in
                            LineMark(x: .value("#", i), y: .value("Score", l.score))
                                .interpolationMethod(.catmullRom)
                                .foregroundStyle(Color.rdAccent)
                            PointMark(x: .value("#", i), y: .value("Score", l.score))
                                .foregroundStyle(l.score >= 90 ? Color.rdGreen : Color.rdAccentLight)
                                .symbolSize(24)
                        }
                    }
                    .chartYScale(domain: 0...100)
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(values: [0, 50, 100]) { _ in
                            AxisGridLine().foregroundStyle(Color.rdStroke)
                            AxisValueLabel().foregroundStyle(Color.rdTextDim)
                        }
                    }
                    .frame(height: 120)
                    Text("Scores of your last \(min(40, logs.count)) exercises").font(.rd(12, .semibold)).foregroundStyle(Color.rdTextFaint)
                } else {
                    Text("Finish a few exercises to see how your timing develops.").font(.rd(14, .semibold)).foregroundStyle(Color.rdTextDim)
                }
            }
        }
    }

    private func stats(_ u: UserProfile) -> some View {
        HStack(spacing: 10) {
            stat("\(u.lessonsCompleted)", "lessons", "checkmark.seal.fill", .rdAccentLight)
            stat("\(u.bestStreak)", "best streak", "flame.fill", .rdOrange)
            stat("\(Set(u.logs.map(\.rhythmID)).count)", "rhythms", "globe.americas.fill", .rdGreen)
        }
    }

    private func stat(_ value: String, _ label: String, _ icon: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.rd(18, .heavy)).foregroundStyle(color)
            Text(value).font(.rd(22, .heavy)).foregroundStyle(.white)
            Text(label).font(.rd(11, .heavy)).textCase(.uppercase).tracking(0.6).foregroundStyle(Color.rdTextDim)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.rdCard))
    }

    private func skills(_ u: UserProfile) -> some View {
        let s = u.skills
        return Card {
            VStack(spacing: 12) {
                ForEach(Skill.allCases.filter { s[$0] != nil }, id: \.self) { k in
                    HStack(spacing: 10) {
                        Image(systemName: k.symbol).font(.rd(15, .heavy)).foregroundStyle(Color.rdAccentLight).frame(width: 24)
                        Text(k.name).font(.rd(15, .bold)).foregroundStyle(.white).frame(width: 110, alignment: .leading)
                        ChunkyProgressBar(value: (s[k] ?? 0) / 100, color: (s[k] ?? 0) >= 75 ? .rdAccent : .rdOrange, height: 12)
                        Text("\(Int((s[k] ?? 0).rounded()))").font(.rd(14, .heavy)).foregroundStyle(Color.rdTextDim).frame(width: 30, alignment: .trailing)
                    }
                }
            }
        }
    }

    private func calibrationRow(_ u: UserProfile) -> some View {
        Button { showCalibration = true; Haptics.tap() } label: {
            HStack(spacing: 14) {
                Image(systemName: "dial.medium.fill").font(.rd(22, .heavy)).foregroundStyle(Color.rdAccentLight).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tap calibration").font(.rd(16, .heavy)).foregroundStyle(.white)
                    Text(u.calibrated ? "Correcting \(Int((u.calibration * 1000).rounded())) ms. Redo it when you change headphones."
                                      : "Not calibrated yet. Takes 20 seconds.")
                        .font(.rd(13, .semibold)).foregroundStyle(Color.rdTextDim).multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.rd(14, .heavy)).foregroundStyle(Color.rdTextFaint)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.rdCard))
        }
        .buttonStyle(.plain)
    }

    private var settings: some View {
        VStack(spacing: 0) {
            toggle("music.note", "Background music", $music)
            toggle("speaker.wave.2.fill", "Sound effects", $sfx)
            toggle("hand.tap.fill", "Sound on your taps", $tapSound)
            toggle("iphone.radiowaves.left.and.right", "Haptics", $haptics)
            toggle("waveform.path", "Pad haptics", $padHaptics)
            Button { confirmReset = true } label: {
                HStack {
                    Image(systemName: "arrow.counterclockwise").frame(width: 28)
                    Text("Reset my progress")
                    Spacer()
                }
                .font(.rd(16, .bold)).foregroundStyle(Color.rdRed)
                .padding(.vertical, 14).padding(.horizontal, 14)
            }
            .buttonStyle(.plain)
            Text("Riddim \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") · all sounds and music are synthesised on your phone.")
                .font(.rd(12, .semibold)).foregroundStyle(Color.rdTextFaint).padding(14)
        }
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.rdCard))
    }

    private func toggle(_ icon: String, _ title: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            HStack {
                Image(systemName: icon).foregroundStyle(Color.rdAccentLight).frame(width: 28)
                Text(title).foregroundStyle(.white)
            }
            .font(.rd(16, .bold))
        }
        .padding(.vertical, 10).padding(.horizontal, 14)
    }
}
