import RiddimCore
import SwiftUI

/// The world-rhythm library and the metronome.
struct GroovesView: View {
    @State private var open: Rhythm?
    @State private var showMetronome = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Grooves").font(.rd(32, .heavy)).foregroundStyle(.white).padding(.top, 6)
                Text("\(Library.all.count) rhythms from \(Set(Library.all.map(\.flag)).count - 1) countries. Play any of them, slow them down, mute parts and tap along.")
                    .font(.rd(15, .semibold)).foregroundStyle(Color.rdTextDim).fixedSize(horizontal: false, vertical: true)
                metronomeCard.rise(0.04)
                ForEach(Array(Region.allCases.enumerated()), id: \.element) { ri, region in
                    let rhythms = Library.rhythms(in: region)
                    if !rhythms.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: region.symbol).foregroundStyle(Color.rdAccentLight)
                            SectionTitle(text: region.name)
                        }
                        .padding(.top, 8)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(Array(rhythms.enumerated()), id: \.element.id) { i, r in
                                tile(r).rise(index: i, step: 0.04, base: ri < 3 ? 0.06 : 0)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter).padding(.bottom, 30)
        }
        .screenBackground()
        .fullScreenCover(item: $open) { r in RhythmDetailView(rhythm: r) }
        .fullScreenCover(isPresented: $showMetronome) { MetronomeView() }
        .onAppear {
            #if DEBUG
            if let id = DebugArgs.value("-openRhythm"), open == nil { open = Library.rhythm(id) }
            if DebugArgs.has("-openMetronome") { showMetronome = true }
            #endif
        }
    }

    private var metronomeCard: some View {
        Button { showMetronome = true; Haptics.tap() } label: {
            HStack(spacing: 14) {
                Image(systemName: "metronome.fill").font(.rd(26, .heavy)).foregroundStyle(.white)
                    .frame(width: 56, height: 56).background(Circle().fill(Color.rdAccent))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Metronome & gap trainer").font(.rd(18, .heavy)).foregroundStyle(.white)
                    Text("Any tempo and meter. Mute bars to test your inner clock.").font(.rd(13, .semibold))
                        .foregroundStyle(Color.rdTextDim).multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.rd(14, .heavy)).foregroundStyle(Color.rdTextFaint)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).fill(Color.rdAccentDeep)
                .overlay(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous).strokeBorder(Color.rdAccent.opacity(0.5), lineWidth: 2)))
        }
        .buttonStyle(.plain)
    }

    private func tile(_ r: Rhythm) -> some View {
        Button { open = r; Haptics.tap(); SFX.play(.tap) } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(r.flag).font(.system(size: 30))
                    Spacer()
                    Text(r.meter).font(.rd(11, .heavy)).foregroundStyle(Color.rdAccentLight)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(Color.rdAccent.opacity(0.14)))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(r.name).font(.rd(17, .heavy)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                Text(r.origin).font(.rd(12, .semibold)).foregroundStyle(Color.rdTextDim).lineLimit(1)
            }
            .padding(14)
            .frame(height: 124)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.rdCard)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.rdStroke, lineWidth: 1.5)))
        }
        .buttonStyle(.plain)
    }
}
