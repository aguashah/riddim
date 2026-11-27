import Foundation
import RiddimCore
import SwiftData

/// One player. Everyone on the phone gets their own lessons, timing stats, calibration and streak.
@Model
final class UserProfile {
    var name: String = ""
    var isActive: Bool = false
    var colorIndex: Int = 0
    var createdAt: Date = Date()
    var hasOnboarded: Bool = false
    var xp: Int = 0
    var streak: Int = 0
    var bestStreak: Int = 0
    var lastPracticeDay: Date?
    var lessonsCompleted: Int = 0
    /// Tier whose colours the app currently wears. Catches up with `rank` once no lesson is on screen.
    var themeTierRaw: Int = 0
    /// Tap latency correction, seconds.
    var calibration: Double = 0
    var calibrated: Bool = false
    /// Running average score per skill, as JSON.
    var skillJSON: String = "{}"
    /// Recent lesson finish times (for the break nudge), as JSON seconds.
    var recentJSON: String = "[]"
    var lastNudge: Date?

    @Relationship(deleteRule: .cascade, inverse: \LessonRecord.owner) var lessonRecords: [LessonRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \TapLog.owner) var tapLogs: [TapLog]? = []

    init(name: String = "") { self.name = name }

    var records: [LessonRecord] { lessonRecords ?? [] }
    var logs: [TapLog] { (tapLogs ?? []).sorted { $0.date < $1.date } }
    var passedLessons: Set<String> { Set(records.filter(\.passed).map(\.lessonID)) }
    var rank: Rank { Rank.forXP(xp) }
    var themeTier: Tier { Tier(rawValue: themeTierRaw) ?? .toeTapper }
    var initial: String { name.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?" }
    var currentStreak: Int { Streak.current(streak: streak, lastDay: lastPracticeDay, now: .now) }
    var practisedToday: Bool { lastPracticeDay.map { Calendar.current.isDateInToday($0) } ?? false }

    var skills: [Skill: Double] {
        get {
            let raw = (try? JSONDecoder().decode([String: Double].self, from: Data(skillJSON.utf8))) ?? [:]
            return Dictionary(uniqueKeysWithValues: raw.compactMap { k, v in Skill(rawValue: k).map { ($0, v) } })
        }
        set {
            let raw = Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.rawValue, $0.value) })
            skillJSON = (try? String(data: JSONEncoder().encode(raw), encoding: .utf8)) ?? "{}"
        }
    }

    var recentLessons: [Date] {
        get { ((try? JSONDecoder().decode([Double].self, from: Data(recentJSON.utf8))) ?? []).map { Date(timeIntervalSince1970: $0) } }
        set { recentJSON = (try? String(data: JSONEncoder().encode(newValue.suffix(8).map(\.timeIntervalSince1970)), encoding: .utf8)) ?? "[]" }
    }
}

@Model
final class LessonRecord {
    var lessonID: String = ""
    var bestScore: Int = 0
    var lastScore: Int = 0
    var passed: Bool = false
    var attempts: Int = 0
    var lastPlayed: Date = Date()
    var owner: UserProfile?

    init(lessonID: String) { self.lessonID = lessonID }
}

/// One finished tapping exercise. Feeds the timing chart and stats.
@Model
final class TapLog {
    var date: Date = Date()
    var score: Int = 0
    var rhythmID: String = ""
    var skillRaw: String = ""
    /// Mean absolute error, seconds.
    var meanError: Double = 0
    /// Mean signed offset, seconds (negative = ahead of the beat).
    var meanOffset: Double = 0
    var drift: Double?
    var owner: UserProfile?

    init(score: Int, rhythmID: String, skill: Skill, meanError: Double, meanOffset: Double, drift: Double?, date: Date = .now) {
        self.score = score; self.rhythmID = rhythmID; skillRaw = skill.rawValue
        self.meanError = meanError; self.meanOffset = meanOffset; self.drift = drift; self.date = date
    }
}

enum ModelSchema {
    static let all: [any PersistentModel.Type] = [UserProfile.self, LessonRecord.self, TapLog.self]
}
