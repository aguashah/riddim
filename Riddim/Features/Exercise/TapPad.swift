import RiddimCore
import SwiftUI
import UIKit

/// Catches touches with their hardware timestamps (SwiftUI gestures don't expose them, and they arrive late).
struct TouchCatcher: UIViewRepresentable {
    let onTouch: (TimeInterval) -> Void

    func makeUIView(context: Context) -> CatcherView {
        let v = CatcherView()
        v.onTouch = onTouch
        v.isMultipleTouchEnabled = true
        v.backgroundColor = .clear
        return v
    }

    func updateUIView(_ v: CatcherView, context: Context) { v.onTouch = onTouch }

    final class CatcherView: UIView {
        var onTouch: ((TimeInterval) -> Void)?
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for t in touches { onTouch?(t.timestamp) }
        }
    }
}

/// The big round drum pad. Presses down onto its lip on every touch.
struct TapPad: View {
    var size: CGFloat = 240
    var enabled = true
    /// Colour flash for the last judgement.
    var flash: Color? = nil
    let onTap: (TimeInterval) -> Void

    @State private var pressed = false
    @State private var ripple = 0

    var body: some View {
        let face = enabled ? Color.rdAccent : Color.rdCardRaised
        let lip = enabled ? Color.rdAccentDark : Color.rdStroke
        ZStack {
            Circle().fill(lip).frame(width: size, height: size).offset(y: 9)
            Circle().fill(face).frame(width: size, height: size)
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: size * 0.06).padding(size * 0.08))
                .overlay(Circle().fill(.white.opacity(0.16)).frame(width: size * 0.5, height: size * 0.16)
                    .offset(x: -size * 0.06, y: -size * 0.3).blur(radius: 6))
                .overlay(Circle().fill((flash ?? .clear).opacity(0.55)).animation(.easeOut(duration: 0.25), value: ripple))
                .overlay {
                    Image(systemName: "hand.tap.fill").font(.system(size: size * 0.2, weight: .heavy)).foregroundStyle(.white.opacity(0.85))
                }
                .offset(y: pressed ? 9 : 0)
        }
        .frame(width: size, height: size + 9)
        .overlay(TouchCatcher { ts in
            guard enabled else { return }
            press()
            onTap(ts)
        })
        .animation(.spring(response: 0.12, dampingFraction: 0.6), value: pressed)
        .accessibilityLabel("Tap pad")
        .accessibilityAddTraits(.allowsDirectInteraction)
    }

    private func press() {
        pressed = true
        ripple += 1
        Haptics.tapPad()
        if RhythmEngine.tapSoundOn { RhythmEngine.shared.hit(.woodblock, velocity: 0.45) }
        Task { try? await Task.sleep(for: .milliseconds(70)); pressed = false }
    }
}
