import SwiftUI
import RiddimCore

/// Colours and badge style for each tier. The whole app's accent recolours when you rank up.
struct TierTheme: Equatable {
    let tier: Tier
    let primary: Color
    let dark: Color
    let light: Color
    let deep: Color
    /// Badge fill, top to bottom.
    let gradient: [Color]
    let symbol: String
    let emoji: String? = nil

    /// The active theme. Set by RootView from the active profile's applied tier.
    nonisolated(unsafe) static var current = TierTheme.for(.toeTapper)

    /// 0 = flat … 4 = fully animated. Higher tiers get rims, wings, rays and shimmer.
    var flair: Int {
        switch tier {
        case .toeTapper, .handClapper: 0
        case .headNodder, .groover: 1
        case .drummer, .pocketMaster: 2
        case .polyrhythmist: 3
        case .legend: 4
        }
    }

    private static func t(_ tier: Tier, _ p: UInt32, _ d: UInt32, _ l: UInt32, _ deep: UInt32, _ g: [UInt32], _ symbol: String) -> TierTheme {
        TierTheme(tier: tier, primary: Color(hex: p), dark: Color(hex: d), light: Color(hex: l), deep: Color(hex: deep),
                  gradient: g.map { Color(hex: $0) }, symbol: symbol)
    }

    static func `for`(_ tier: Tier) -> TierTheme {
        switch tier {
        case .toeTapper:     t(tier, 0x2F80FF, 0x1A56C4, 0x8BBBFF, 0x0B1E3D, [0x6AA6FF, 0x1A56C4], "shoeprints.fill")
        case .handClapper:   t(tier, 0x14B8A6, 0x0B7F73, 0x7FE3D8, 0x06302C, [0x4FDCCB, 0x0B7F73], "hands.clap.fill")
        case .headNodder:    t(tier, 0x22C55E, 0x15803D, 0x86EFAC, 0x0A2E18, [0x5EE08E, 0x15803D], "music.note")
        case .groover:       t(tier, 0xF97316, 0xB34A08, 0xFDBA74, 0x3A1806, [0xFF9F55, 0xB34A08], "waveform")
        case .drummer:       t(tier, 0xE11D48, 0x9F1239, 0xFDA4AF, 0x3A0714, [0xF4567A, 0x9F1239], "music.quarternote.3")
        case .pocketMaster:  t(tier, 0xD946EF, 0x9D1FB0, 0xF0ABFC, 0x330A3B, [0xE97FF7, 0x9D1FB0], "metronome.fill")
        case .polyrhythmist: t(tier, 0x7C3AED, 0x5221B5, 0xC4B5FD, 0x1B0D3D, [0xA78BFA, 0x5221B5, 0x2E1065], "circle.hexagongrid.fill")
        case .legend:        t(tier, 0x4F46E5, 0x312BA8, 0xA5F3FC, 0x120F3A, [0x22D3EE, 0x818CF8, 0xF472B6], "crown.fill")
        }
    }

    /// Aurora shimmer for the top tier's ring and text.
    static let aurora: [Color] = [Color(hex: 0x22D3EE), Color(hex: 0x818CF8), Color(hex: 0xF472B6), Color(hex: 0xFDE68A), Color(hex: 0x22D3EE)]
}
