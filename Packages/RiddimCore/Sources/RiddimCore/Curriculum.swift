import Foundation

/// What a tapping exercise trains. Running averages per skill feed "Practice weak spots".
public enum Skill: String, CaseIterable, Sendable {
    case pulse, subdivision, steady, syncopation, oddMeter, polyrhythm

    public var name: String {
        switch self {
        case .pulse: "Pulse"
        case .subdivision: "Subdivision"
        case .steady: "Inner clock"
        case .syncopation: "Syncopation"
        case .oddMeter: "Odd meters"
        case .polyrhythm: "Polyrhythm"
        }
    }
    public var symbol: String {
        switch self {
        case .pulse: "metronome.fill"
        case .subdivision: "square.split.2x1.fill"
        case .steady: "timer"
        case .syncopation: "waveform.path"
        case .oddMeter: "7.circle.fill"
        case .polyrhythm: "circle.grid.cross.fill"
        }
    }
}

public struct InfoCard: Sendable, Equatable {
    public let id: String
    public let title: String
    public let body: String
    /// A rhythm you can play from the card.
    public let listen: String?
}

public struct Quiz: Sendable, Equatable {
    public let id: String
    public let question: String
    public let options: [String]
    public let answer: Int
    /// The card (in the same lesson) that teaches the answer. nil only in checkpoints and reviews.
    public let tip: String?
    /// A phrase from that card that contains the answer. A unit test checks it is really there.
    public let key: String?
    public let listen: String?
}

public struct TapExercise: Sendable, Equatable {
    public let id: String
    public let title: String
    public let instructions: String
    public let spec: TapSpec
    public let skill: Skill
}

public enum Item: Sendable, Equatable {
    case card(InfoCard)
    case quiz(Quiz)
    case tap(TapExercise)

    public var isScored: Bool { if case .card = self { false } else { true } }
    public var id: String {
        switch self {
        case .card(let c): c.id
        case .quiz(let q): q.id
        case .tap(let t): t.id
        }
    }
    /// Rough length in seconds.
    public var estimatedSeconds: Double {
        switch self {
        case .card: 20
        case .quiz: 12
        case .tap(let t): Arranger.exercise(t.spec, sampleRate: 1000)?.duration ?? 20
        }
    }
}

public struct Lesson: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let goal: String
    public let symbol: String
    public let items: [Item]
    public let isCheckpoint: Bool
    public let isStarter: Bool
    public let tip: String?

    public var passMark: Int { isCheckpoint ? 75 : (isStarter ? 60 : 70) }
    public var taps: [TapExercise] { items.compactMap { if case .tap(let t) = $0 { t } else { nil } } }
    public var minutes: Int { max(1, Int((items.map(\.estimatedSeconds).reduce(0, +) / 60).rounded())) }
}

public struct LessonUnit: Identifiable, Sendable {
    public let id: Int
    public let title: String
    public let subtitle: String
    public let symbol: String
    public let lessons: [Lesson]
}

public enum Curriculum {
    public static let units: [LessonUnit] = Content.units
    public static let allLessons: [Lesson] = units.flatMap(\.lessons)

    public static func lesson(id: String) -> Lesson? { allLessons.first { $0.id == id } }
    public static func unit(of lessonID: String) -> LessonUnit? { units.first { $0.lessons.contains { $0.id == lessonID } } }

    /// A lesson opens when the one before it is passed.
    public static func isUnlocked(_ id: String, passed: Set<String>) -> Bool {
        guard let i = allLessons.firstIndex(where: { $0.id == id }) else { return false }
        return i == 0 || passed.contains(allLessons[i - 1].id)
    }

    /// A practice lesson from passed lessons' exercises in your two weakest skills. nil until there's enough to pick from.
    public static func weakSpots(averages: [Skill: Double], passed: Set<String>) -> Lesson? {
        let pool = allLessons.filter { passed.contains($0.id) }.flatMap(\.taps)
        let skills = Skill.allCases.filter { s in averages[s] != nil && pool.contains { $0.skill == s } }
            .sorted { averages[$0]! < averages[$1]! }.prefix(2)
        guard !skills.isEmpty else { return nil }
        var picks: [TapExercise] = []
        for s in skills {
            let options = pool.filter { $0.skill == s }
            picks += options.suffix(2)
        }
        guard !picks.isEmpty else { return nil }
        let names = skills.map(\.name).joined(separator: " & ")
        return Lesson(id: "weak-\(skills.map(\.rawValue).joined(separator: "-"))", title: "Weak spots",
                      goal: "Extra practice on \(names.lowercased()), your lowest skills right now.",
                      symbol: "scope", items: picks.map { .tap($0) }, isCheckpoint: false, isStarter: false, tip: nil)
    }
}
