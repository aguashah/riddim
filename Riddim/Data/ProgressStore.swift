import Foundation
import RiddimCore
import SwiftData

struct LessonOutcome {
    let title: String
    let isCheckpoint: Bool
    let average: Int
    let passed: Bool
    let passMark: Int
    let xpGained: Int
    let streakBefore: Int
    let streakAfter: Int
    let isNewBest: Bool
    /// Average timing error over the lesson's taps, seconds (nil if it had none).
    var meanError: Double?
    var tendency: String?
    var rankBefore: Rank = .forXP(0)
    var rankAfter: Rank = .forXP(0)
    var suggestBreak = false
    var promoted: Bool { rankAfter.level > rankBefore.level }
}

@MainActor
enum ProgressStore {
    // MARK: Profiles

    static func allProfiles(_ ctx: ModelContext) -> [UserProfile] {
        (try? ctx.fetch(FetchDescriptor<UserProfile>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
    }

    /// The person currently playing. Creates an unnamed one on first launch.
    static func profile(_ ctx: ModelContext) -> UserProfile {
        let all = allProfiles(ctx)
        if let p = all.first(where: \.isActive) { return p }
        if let p = all.first { p.isActive = true; try? ctx.save(); return p }
        let p = UserProfile()
        p.isActive = true
        ctx.insert(p)
        try? ctx.save()
        return p
    }

    static func switchTo(_ p: UserProfile, _ ctx: ModelContext) {
        for other in allProfiles(ctx) { other.isActive = other === p }
        try? ctx.save()
        RhythmEngine.shared.calibration = p.calibration
    }

    @discardableResult
    static func addProfile(named name: String, _ ctx: ModelContext) -> UserProfile {
        let p = UserProfile(name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        p.colorIndex = allProfiles(ctx).count
        ctx.insert(p)
        switchTo(p, ctx)
        return p
    }

    static func delete(_ p: UserProfile, _ ctx: ModelContext) {
        let all = allProfiles(ctx)
        guard all.count > 1 else { return }
        let wasActive = p.isActive
        ctx.delete(p)
        if wasActive, let next = all.first(where: { $0 !== p }) { next.isActive = true; RhythmEngine.shared.calibration = next.calibration }
        try? ctx.save()
    }

    /// Let the app's colours catch up with the active person's rank (call when no lesson is on screen).
    static func syncTheme(_ ctx: ModelContext) {
        let p = profile(ctx)
        if p.themeTierRaw != p.rank.tier.rawValue {
            p.themeTierRaw = p.rank.tier.rawValue
            try? ctx.save()
        }
    }

    static func setCalibration(_ seconds: Double, _ ctx: ModelContext) {
        let p = profile(ctx)
        p.calibration = seconds
        p.calibrated = true
        RhythmEngine.shared.calibration = seconds
        try? ctx.save()
    }

    // MARK: Logging

    /// Logs one tapping exercise and updates the running skill average.
    static func log(_ report: TapReport, rhythmID: String, skill: Skill, _ ctx: ModelContext) {
        let user = profile(ctx)
        let l = TapLog(score: report.score, rhythmID: rhythmID, skill: skill, meanError: report.meanError,
                       meanOffset: report.meanOffset, drift: report.drift)
        ctx.insert(l); l.owner = user
        var s = user.skills
        s[skill] = s[skill].map { $0 * 0.7 + Double(report.score) * 0.3 } ?? Double(report.score)
        user.skills = s
        // Keep the log bounded.
        let logs = user.logs
        if logs.count > 300 { for old in logs.prefix(logs.count - 300) { ctx.delete(old) } }
        try? ctx.save()
    }

    private static func bumpStreak(_ user: UserProfile) -> (before: Int, after: Int) {
        let before = user.currentStreak
        user.streak = Streak.updated(streak: user.streak, lastDay: user.lastPracticeDay, now: .now)
        user.bestStreak = max(user.bestStreak, user.streak)
        user.lastPracticeDay = .now
        return (before, user.streak)
    }

    // MARK: Lessons

    static func record(lesson: Lesson, scores: [Int], reports: [TapReport], _ ctx: ModelContext) -> LessonOutcome {
        let avg = scores.isEmpty ? 0 : Int((Double(scores.reduce(0, +)) / Double(scores.count)).rounded())
        let passed = avg >= lesson.passMark
        let user = profile(ctx)
        let isPractice = lesson.id.hasPrefix("weak-")

        var isNewBest = false
        if !isPractice {
            let rec = user.records.first { $0.lessonID == lesson.id }
                ?? { let r = LessonRecord(lessonID: lesson.id); ctx.insert(r); r.owner = user; return r }()
            isNewBest = avg > rec.bestScore && rec.attempts > 0
            rec.attempts += 1
            rec.lastScore = avg
            rec.bestScore = max(rec.bestScore, avg)
            rec.lastPlayed = .now
            if passed && !rec.passed { rec.passed = true; user.lessonsCompleted += 1 }
        }

        let streak = bumpStreak(user)
        let xp = XP.forLesson(score: avg, passed: passed)
        let rankBefore = user.rank
        user.xp += xp
        user.recentLessons = user.recentLessons + [.now]
        let nudge = BreakNudge.suggests(lessonTimes: user.recentLessons, lastNudge: user.lastNudge, now: .now)
        if nudge { user.lastNudge = .now }
        try? ctx.save()

        let errs = reports.filter { $0.hits > 0 }.map(\.meanError)
        let worst = reports.filter { TimingScorer.tendency($0) != nil }.last
        return LessonOutcome(title: lesson.title, isCheckpoint: lesson.isCheckpoint, average: avg, passed: passed,
                             passMark: lesson.passMark, xpGained: xp, streakBefore: streak.before, streakAfter: streak.after,
                             isNewBest: isNewBest, meanError: errs.isEmpty ? nil : errs.reduce(0, +) / Double(errs.count),
                             tendency: worst.flatMap(TimingScorer.tendency), rankBefore: rankBefore, rankAfter: user.rank,
                             suggestBreak: nudge)
    }

    /// Free tap-along in the Grooves tab.
    static func recordPractice(rhythm: Rhythm, report: TapReport, _ ctx: ModelContext) -> LessonOutcome {
        let user = profile(ctx)
        log(report, rhythmID: rhythm.id, skill: .steady, ctx)
        let streak = bumpStreak(user)
        let xp = XP.forPractice(score: report.score)
        let rankBefore = user.rank
        user.xp += xp
        try? ctx.save()
        return LessonOutcome(title: rhythm.name, isCheckpoint: false, average: report.score, passed: true, passMark: 0, xpGained: xp,
                             streakBefore: streak.before, streakAfter: streak.after, isNewBest: false,
                             meanError: report.hits > 0 ? report.meanError : nil, tendency: TimingScorer.tendency(report),
                             rankBefore: rankBefore, rankAfter: user.rank)
    }

    static func resetProgress(_ ctx: ModelContext) {
        let p = profile(ctx)
        for r in p.records { ctx.delete(r) }
        for l in p.tapLogs ?? [] { ctx.delete(l) }
        p.xp = 0; p.streak = 0; p.bestStreak = 0; p.lastPracticeDay = nil; p.lessonsCompleted = 0; p.themeTierRaw = 0
        p.skillJSON = "{}"; p.recentJSON = "[]"
        try? ctx.save()
    }

    #if DEBUG
    /// `-demoData` launch argument: realistic sample data for screenshots and UI work.
    static func seedDemo(_ ctx: ModelContext) {
        try? ctx.delete(model: UserProfile.self)
        try? ctx.delete(model: LessonRecord.self)
        try? ctx.delete(model: TapLog.self)
        let p = UserProfile(name: "Alex")
        p.isActive = true; p.hasOnboarded = true; p.calibrated = true; p.calibration = 0.012
        ctx.insert(p)
        ctx.insert(UserProfile(name: "Sam"))
        let cal = Calendar.current
        let n = Int(DebugArgs.value("-demoLessons") ?? "") ?? 14
        for l in Curriculum.allLessons.prefix(n) {
            let r = LessonRecord(lessonID: l.id); r.bestScore = [92, 84, 100, 81, 74][l.id.count % 5]; r.lastScore = r.bestScore
            r.passed = true; r.attempts = 1
            ctx.insert(r); r.owner = p
        }
        let rhythms = ["pulse", "eighths", "backbeat", "offbeats", "swing", "tresillo", "son32", "onedrop"]
        for i in 0..<24 {
            let score = min(100, 58 + i * 2 + (i % 3) * 4)
            let skill = Skill.allCases[i % 4]
            let l = TapLog(score: score, rhythmID: rhythms[i % rhythms.count], skill: skill,
                           meanError: 0.07 - Double(i) * 0.0018, meanOffset: -0.02 + Double(i % 5) * 0.004, drift: nil,
                           date: cal.date(byAdding: .hour, value: -(24 - i) * 9, to: .now)!)
            ctx.insert(l); l.owner = p
        }
        p.skills = [.pulse: 91, .subdivision: 84, .steady: 68, .syncopation: 77]
        p.xp = Int(DebugArgs.value("-demoXP") ?? "") ?? 215; p.streak = 5; p.bestStreak = 9; p.lessonsCompleted = n
        p.themeTierRaw = p.rank.tier.rawValue
        p.lastPracticeDay = cal.date(byAdding: .day, value: -1, to: .now)
        try? ctx.save()
    }
    #endif
}
