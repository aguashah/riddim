import RiddimCore
import SwiftData
import SwiftUI

extension Color {
    static let profilePalette: [Color] = [.rdAccent, .rdGold, .rdOrange, Color(hex: 0x3DD68C), Color(hex: 0xB07CFF), .rdRed]
    static func profile(_ i: Int) -> Color { profilePalette[((i % profilePalette.count) + profilePalette.count) % profilePalette.count] }
}

/// Round initial badge for a person.
struct Avatar: View {
    let profile: UserProfile
    var size: CGFloat = 36

    var body: some View {
        Text(profile.initial)
            .font(.rd(size * 0.48, .heavy)).foregroundStyle(.black)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.profile(profile.colorIndex)))
    }
}

/// Full-screen "What's your name?" step. Shown before anything else until the active person has a name.
struct NameSetupView: View {
    @Environment(\.modelContext) private var ctx
    let existing: UserProfile?
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            HeroIcon(symbol: "person.fill", color: .rdAccent)
            VStack(spacing: 10) {
                Text("What's your name?").font(.rd(32, .heavy)).foregroundStyle(.white)
                Text("Everyone on this phone gets their own lessons, timing stats and streak.")
                    .font(.rd(17, .semibold)).foregroundStyle(Color.rdTextDim)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)
            }
            NameField(name: $name, focused: $focused, onSubmit: save)
                .padding(.horizontal, Metrics.gutter)
            Spacer()
            Spacer()
            Button("Continue", action: save)
                .buttonStyle(.chunky)
                .disabled(trimmed.isEmpty)
                .opacity(trimmed.isEmpty ? 0.5 : 1)
                .padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
        }
        .screenBackground()
        .onAppear { focused = true }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func save() {
        guard !trimmed.isEmpty else { Haptics.warning(); return }
        let p = existing ?? ProgressStore.profile(ctx)
        p.name = trimmed
        try? ctx.save()
        Haptics.success()
    }
}

struct NameField: View {
    @Binding var name: String
    var focused: FocusState<Bool>.Binding
    let onSubmit: () -> Void

    var body: some View {
        TextField("", text: $name, prompt: Text("Your name").foregroundStyle(Color.rdTextFaint))
            .font(.rd(22, .heavy)).foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused(focused)
            .onSubmit(onSubmit)
            .onChange(of: name) { _, v in if v.count > 20 { name = String(v.prefix(20)) } }
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.rdCard)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.rdAccent.opacity(0.6), lineWidth: 2)))
    }
}

/// Top-bar button: shows who is training, opens the switcher.
struct ProfileButton: View {
    let profile: UserProfile
    @State private var show = false

    var body: some View {
        Button { show = true; Haptics.tap() } label: { Avatar(profile: profile, size: 34) }
            .buttonStyle(.plain)
            .accessibilityLabel("\(profile.name). Switch person")
            .sheet(isPresented: $show) {
                ProfilesSheet()
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Color.rdBackground)
            }
    }
}

struct ProfilesSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]
    @State private var adding = false
    @State private var newName = ""
    @State private var toDelete: UserProfile?
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Who's playing?").font(.rd(26, .heavy)).foregroundStyle(.white).padding(.top, 22)

                ForEach(profiles.filter { !$0.name.isEmpty }) { p in row(p) }

                if adding {
                    NameField(name: $newName, focused: $focused, onSubmit: add)
                    Button("Add \(newName.trimmingCharacters(in: .whitespaces).isEmpty ? "person" : newName)", action: add)
                        .buttonStyle(.chunky(.primary, height: 50))
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                } else {
                    Button { adding = true; focused = true } label: { Label("Add a person", systemImage: "person.badge.plus") }
                        .buttonStyle(.chunky(.secondary, height: 50))
                }
                Text("Each person keeps their own lessons, XP, streak and timing calibration.")
                    .font(.rd(13, .semibold)).foregroundStyle(Color.rdTextFaint)
            }
            .padding(.horizontal, Metrics.gutter).padding(.bottom, 24)
        }
        .confirmationDialog("Delete \(toDelete?.name ?? "")? Their lessons and progress are removed from this phone. This can't be undone.",
                            isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if let p = toDelete { ProgressStore.delete(p, ctx) }; toDelete = nil }
            Button("Cancel", role: .cancel) { toDelete = nil }
        }
    }

    private func row(_ p: UserProfile) -> some View {
        HStack(spacing: 14) {
            Avatar(profile: p, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(p.name).font(.rd(18, .heavy)).foregroundStyle(.white)
                Text(subtitle(p)).font(.rd(13, .semibold)).foregroundStyle(Color.rdTextDim)
            }
            Spacer()
            if p.isActive {
                Image(systemName: "checkmark.circle.fill").font(.rd(24, .heavy)).foregroundStyle(Color.rdAccent)
            } else if profiles.count > 1 {
                Button { toDelete = p } label: {
                    Image(systemName: "trash").font(.rd(16, .bold)).foregroundStyle(Color.rdTextFaint).padding(8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(p.isActive ? Color.rdAccentDeep : Color.rdCard))
        .contentShape(Rectangle())
        .onTapGesture {
            guard !p.isActive else { dismiss(); return }
            ProgressStore.switchTo(p, ctx)
            Haptics.success()
            dismiss()
        }
    }

    private func subtitle(_ p: UserProfile) -> String {
        let best = "\(p.lessonsCompleted) lessons"
        return "\(p.rank.title) · \(best)"
    }

    private func add() {
        let n = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return }
        ProgressStore.addProfile(named: n, ctx)
        Haptics.success()
        dismiss()
    }
}
