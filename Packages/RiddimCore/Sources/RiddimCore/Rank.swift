import Foundation

/// Rhythm ranks, earned with XP: from tapping your toe to keeping any riddim on Earth.
/// Every tier but the last has three divisions (I → III).
public enum Tier: Int, CaseIterable, Comparable, Sendable {
    case toeTapper, handClapper, headNodder, groover, drummer, pocketMaster, polyrhythmist, legend

    public var name: String {
        ["Toe Tapper", "Hand Clapper", "Head Nodder", "Groover", "Drummer", "Pocket Master", "Polyrhythmist", "Riddim Legend"][rawValue]
    }

    public var fact: String {
        switch self {
        case .toeTapper: "Feeling the beat. Everyone starts here."
        case .handClapper: "Clapping along without drifting."
        case .headNodder: "The groove is in your neck now."
        case .groover: "Rhythms from three continents under your fingers."
        case .drummer: "You can keep time when the music stops."
        case .pocketMaster: "Right in the pocket: not early, not late."
        case .polyrhythmist: "Three against two, 7/8, 12 beats of flamenco. Easy."
        case .legend: "Any riddim, any culture, any tempo."
        }
    }

    /// XP needed to enter the tier.
    public var minXP: Int { [0, 100, 250, 500, 850, 1300, 1900, 2800][rawValue] }
    public var next: Tier? { Tier(rawValue: rawValue + 1) }
    public var hasDivisions: Bool { self != .legend }

    public func divisionXP(_ division: Int) -> Int {
        guard let next else { return minXP }
        let step = Double(next.minXP - minXP) / 3
        return minXP + Int((step * Double(division - 1)).rounded(.up))
    }

    public static func < (a: Tier, b: Tier) -> Bool { a.rawValue < b.rawValue }
}

public struct Rank: Equatable, Sendable {
    public let tier: Tier
    /// 1...3 (always 1 at the top).
    public let division: Int
    /// 0...1 progress to the next division (1 at the top).
    public let progress: Double
    /// XP still needed for the next division or tier; nil at the very top.
    public let xpToNext: Int?
    public let xp: Int

    public var title: String { tier.hasDivisions ? "\(tier.name) \(["I", "II", "III"][division - 1])" : tier.name }
    /// Ordering value: tier, then division.
    public var level: Int { tier.rawValue * 3 + division }

    public static func forXP(_ xp: Int) -> Rank {
        let xp = max(0, xp)
        let tier = Tier.allCases.last { xp >= $0.minXP } ?? .toeTapper
        guard let next = tier.next else { return Rank(tier: tier, division: 1, progress: 1, xpToNext: nil, xp: xp) }
        let step = Double(next.minXP - tier.minXP) / 3
        let into = Double(xp - tier.minXP)
        let division = min(3, Int(into / step) + 1)
        let divStart = Double(tier.minXP) + step * Double(division - 1)
        let divEnd = division == 3 ? Double(next.minXP) : divStart + step
        let progress = min(1, max(0, (Double(xp) - divStart) / (divEnd - divStart)))
        return Rank(tier: tier, division: division, progress: progress, xpToNext: Int((divEnd - Double(xp)).rounded(.up)), xp: xp)
    }
}

public enum XP {
    /// 10 + score/10, +5 for 95+, 2 for a failed try (showing up counts).
    public static func forLesson(score: Int, passed: Bool) -> Int {
        guard passed else { return 2 }
        return 10 + score / 10 + (score >= 95 ? 5 : 0)
    }
    /// Free practice in the Grooves tab.
    public static func forPractice(score: Int) -> Int { max(1, score / 12) }
}

public enum Streak {
    public static func updated(streak: Int, lastDay: Date?, now: Date, calendar: Calendar = .current) -> Int {
        guard let last = lastDay else { return 1 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return max(streak, 1)
        case 1: return streak + 1
        default: return 1
        }
    }

    /// Streak as shown today: still alive if the last practice was today or yesterday.
    public static func current(streak: Int, lastDay: Date?, now: Date, calendar: Calendar = .current) -> Int {
        guard let last = lastDay else { return 0 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)).day ?? 0
        return days <= 1 ? streak : 0
    }
}

public enum BreakNudge {
    /// After 4 lessons within 40 minutes, suggest a break (at most every 20 minutes). Never blocks anything.
    public static func suggests(lessonTimes: [Date], lastNudge: Date?, now: Date) -> Bool {
        let recent = lessonTimes.filter { now.timeIntervalSince($0) <= 40 * 60 }
        guard recent.count >= 4 else { return false }
        if let l = lastNudge, now.timeIntervalSince(l) < 20 * 60 { return false }
        return true
    }
}
