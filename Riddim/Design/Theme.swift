import SwiftUI
import UIKit

// MARK: - Palette (one bright accent on black)

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    static let rdBackground = Color(hex: 0x000000)
    static let rdCard = Color(hex: 0x121417)
    static let rdCardRaised = Color(hex: 0x1B1F24)
    static let rdStroke = Color(hex: 0x262B32)

    // The accent family follows the player's tier (see TierTheme). Toe Tapper is the original blue.
    static var rdAccent: Color { TierTheme.current.primary }
    static var rdAccentDark: Color { TierTheme.current.dark }
    static var rdAccentLight: Color { TierTheme.current.light }
    static var rdAccentDeep: Color { TierTheme.current.deep }

    static let rdGold = Color(hex: 0xFFC53D)
    static let rdGoldDark = Color(hex: 0xC48A00)
    static let rdOrange = Color(hex: 0xFF8A1F)
    static let rdRed = Color(hex: 0xFF4D5A)
    static let rdRedDark = Color(hex: 0xB8242F)
    static let rdGreen = Color(hex: 0x2BD98B)
    static let rdGreenDark = Color(hex: 0x14935A)

    static let rdText = Color.white
    static let rdTextDim = Color(hex: 0x8D95A1)
    static let rdTextFaint = Color(hex: 0x4D5560)
}

// MARK: - Type: SF Pro Rounded, bold

extension Font {
    static func rd(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

enum Metrics {
    static let gutter: CGFloat = 20
    static let corner: CGFloat = 20
    static let lip: CGFloat = 5
}

// MARK: - Haptics

@MainActor
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let notify = UINotificationFeedbackGenerator()

    static var enabled: Bool { UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true }

    static func tap() { guard enabled else { return }; light.impactOccurred() }
    static func tick() { guard enabled else { return }; rigid.impactOccurred(intensity: 0.6) }
    static func gentle() { guard enabled else { return }; soft.impactOccurred(intensity: 0.8) }
    static func strong() { guard enabled else { return }; heavy.impactOccurred() }
    static func success() { guard enabled else { return }; notify.notificationOccurred(.success) }
    static func warning() { guard enabled else { return }; notify.notificationOccurred(.warning) }
    static func error() { guard enabled else { return }; notify.notificationOccurred(.error) }
    /// Every pad hit. Separate toggle, since some players find it distracting.
    static func tapPad() {
        guard enabled, UserDefaults.standard.object(forKey: "padHaptics") as? Bool ?? true else { return }
        rigid.impactOccurred(intensity: 0.9)
    }
}
