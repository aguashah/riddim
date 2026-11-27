import XCTest
@testable import RiddimCore

final class LibraryTests: XCTestCase {
    func testEveryTrackMatchesItsCycle() {
        for r in Library.all {
            XCTAssertEqual(r.groups.reduce(0, +), r.steps, "\(r.id) groups")
            for t in r.tracks { XCTAssertEqual(t.hits.count, r.steps, "\(r.id) \(t.label)") }
            XCTAssertFalse(r.tapSteps.isEmpty, "\(r.id) has nothing to tap")
            XCTAssertTrue(r.tapTracks.allSatisfy { $0 < r.tracks.count }, r.id)
            XCTAssertTrue(r.bpmRange.contains(r.bpm), r.id)
        }
    }

    func testIDsAreUnique() {
        XCTAssertEqual(Set(Library.all.map(\.id)).count, Library.all.count)
    }

    func testManyCultures() {
        let regions = Set(Library.all.map(\.region))
        XCTAssertGreaterThanOrEqual(regions.count, 8)
        XCTAssertGreaterThanOrEqual(Set(Library.all.map(\.flag)).count, 14)
    }

    func testKnownPatterns() {
        XCTAssertEqual(Library.rhythm("son32")!.tapSteps, [0, 3, 6, 10, 12])
        XCTAssertEqual(Library.rhythm("rumba")!.tapSteps, [0, 3, 7, 10, 12])
        XCTAssertEqual(Library.rhythm("bell12")!.tapSteps, [0, 2, 4, 5, 7, 9, 11])
        XCTAssertEqual(Library.rhythm("teentaal")!.tapSteps, [0, 4, 12])
        XCTAssertEqual(Library.rhythm("solea")!.tapSteps, [2, 5, 7, 9, 11])
        XCTAssertEqual(Library.rhythm("rupak")!.tapSteps, [3, 5])
        XCTAssertEqual(Library.rhythm("maqsum")!.tapSteps, [0, 1, 3, 4, 6])
    }

    func testEveryInstrumentRenders() {
        for i in Instrument.allCases {
            let s = DrumSynth.render(i, sampleRate: 48_000)
            XCTAssertFalse(s.isEmpty, "\(i)")
            let peak = s.map(abs).max() ?? 0
            XCTAssertGreaterThan(peak, 0.1, "\(i) is silent")
            XCTAssertLessThanOrEqual(peak, 0.91, "\(i) clips")
            XCTAssertFalse(s.contains { $0.isNaN }, "\(i)")
        }
    }
}

final class ArrangementTests: XCTestCase {
    func testCountInThenTargets() {
        let a = Arranger.exercise(TapSpec("pulse", bpm: 60, guide: 2, solo: 1, mode: .silent), sampleRate: 1000)!
        XCTAssertEqual(a.sections.first?.kind, .countIn)
        // 4 beats count-in at 60 BPM, then 3 cycles of 4 beats.
        XCTAssertEqual(a.targets.count, 12)
        XCTAssertEqual(a.targets.first!.time, 4, accuracy: 0.001)
        XCTAssertEqual(a.targets.filter(\.solo).count, 4)
        // Nothing plays in the silent cycle except the closing downbeat.
        let soloStart = 12000, soloEnd = 16000
        XCTAssertTrue(a.events.filter { $0.frame >= soloStart && $0.frame < soloEnd }.isEmpty)
    }

    func testMuteOnlyMutesTapLine() {
        let a = Arranger.exercise(TapSpec("backbeat", bpm: 120, guide: 1, solo: 1), sampleRate: 1000)!
        let cycle = Int(a.cycleSeconds * 1000)
        let soloStart = Int(a.sections.first { $0.kind == .solo }!.start * 1000)
        let soloEvents = a.events.filter { $0.frame >= soloStart && $0.frame < soloStart + cycle }
        XCTAssertFalse(soloEvents.contains { $0.instrument == .snare })
        XCTAssertTrue(soloEvents.contains { $0.instrument == .kick })
    }

    func testEchoTargetsOnlyInResponses() {
        let a = Arranger.exercise(TapSpec("tresillo", bpm: 90, guide: 3, echo: true), sampleRate: 1000)!
        let responses = a.sections.filter { $0.kind == .response }
        XCTAssertEqual(responses.count, 3)
        XCTAssertTrue(a.targets.allSatisfy { t in responses.contains { t.time >= $0.start && t.time < $0.end } })
        XCTAssertEqual(a.targets.count, 9)
    }

    func testOddMeterCountIn() {
        let a = Arranger.exercise(TapSpec("rachenitsa", bpm: 140, guide: 2), sampleRate: 1000)!
        // Count-in clicks on 2 + 2 + 3.
        let countIn = a.events.filter { Double($0.frame) / 1000 < a.sections[0].end }
        XCTAssertEqual(countIn.count, 3)
    }
}

final class TimingTests: XCTestCase {
    private func targets(_ times: [Double], solo: Bool = false) -> [Target] { times.map { Target(time: $0, solo: solo, visible: true) } }

    func testPerfectTapsScore100() {
        let t = targets([1, 2, 3, 4])
        let r = TimingScorer.score(targets: t, taps: [1.01, 1.99, 3.0, 4.02], tolerance: .normal, minGap: 1)
        XCTAssertEqual(r.score, 100)
        XCTAssertEqual(r.extras, 0)
    }

    func testMissesAndExtras() {
        let t = targets([1, 2, 3, 4])
        let r = TimingScorer.score(targets: t, taps: [1, 2, 2.5, 4], tolerance: .normal, minGap: 1)
        XCTAssertEqual(r.hits, 3)
        XCTAssertEqual(r.extras, 1)
        XCTAssertEqual(r.score, Int(((3 - 0.25) / 4 * 100).rounded()))
    }

    func testEarlyStartIsIgnored() {
        let t = targets([2, 3])
        let r = TimingScorer.score(targets: t, taps: [0.2, 0.5, 2, 3], tolerance: .normal, minGap: 1)
        XCTAssertEqual(r.extras, 0)
        XCTAssertEqual(r.score, 100)
    }

    func testOffsetSign() {
        let r = TimingScorer.score(targets: targets([1, 2, 3, 4]), taps: [0.95, 1.95, 2.95, 3.95], tolerance: .normal, minGap: 1)
        XCTAssertEqual(r.meanOffset, -0.05, accuracy: 0.001)
    }

    func testRushingIsDetected() {
        // Taps creep earlier: 0, -18, -36 … ms.
        let times = (0..<8).map { 10 + Double($0) * 0.5 }
        let taps = times.enumerated().map { $1 - Double($0) * 0.018 }
        let r = TimingScorer.score(targets: targets(times, solo: true), taps: taps, tolerance: .normal, minGap: 0.5)
        XCTAssertNotNil(r.drift)
        XCTAssertGreaterThan(r.drift!, 1)
        XCTAssertTrue(TimingScorer.tendency(r)?.contains("sped up") ?? false)
    }

    func testWindowsNeverOverlap() {
        let t = Tolerance.starter.clamped(minGap: 0.1)
        XCTAssertLessThanOrEqual(t.ok, 0.05)
        XCTAssertLessThan(t.perfect, t.good)
    }

    func testCalibrationMedian() {
        let targets = (0..<10).map { Double($0) * 0.6 }
        let taps = targets.map { $0 + 0.08 }
        XCTAssertEqual(TimingScorer.calibration(targets: targets, taps: taps)!, 0.08, accuracy: 0.001)
    }
}

final class CurriculumTests: XCTestCase {
    func testEightUnitsOfSix() {
        XCTAssertEqual(Curriculum.units.count, 8)
        for u in Curriculum.units {
            XCTAssertEqual(u.lessons.count, 6, "unit \(u.id)")
            XCTAssertTrue(u.lessons.last!.isCheckpoint, "unit \(u.id) ends with a checkpoint")
        }
        XCTAssertEqual(Set(Curriculum.allLessons.map(\.id)).count, Curriculum.allLessons.count)
    }

    func testEveryRhythmExistsAndBuilds() {
        for l in Curriculum.allLessons {
            for t in l.taps {
                XCTAssertNotNil(Library.rhythm(t.spec.rhythmID), "\(l.id) \(t.id)")
                let a = Arranger.exercise(t.spec, sampleRate: 1000)
                XCTAssertNotNil(a)
                XCTAssertGreaterThanOrEqual(a?.targets.count ?? 0, 4, "\(l.id) \(t.id) too short")
                XCTAssertGreaterThan(a?.duration ?? 0, 10, "\(l.id) \(t.id) too short")
            }
            for case .card(let c) in l.items { if let id = c.listen { XCTAssertNotNil(Library.rhythm(id), "\(l.id) \(c.id)") } }
            XCTAssertTrue(l.items.contains { $0.isScored }, l.id)
        }
    }

    /// Read → quiz → do: never ask before a card has taught the answer.
    func testNoQuizBeforeTeaching() {
        for l in Curriculum.allLessons {
            for (i, item) in l.items.enumerated() {
                guard case .quiz(let q) = item else { continue }
                XCTAssertTrue(q.options.indices.contains(q.answer), "\(l.id) \(q.id)")
                if l.isCheckpoint { continue }
                guard let tip = q.tip, let key = q.key else { XCTFail("\(l.id) \(q.id) has no teaching card"); continue }
                let cardIndex = l.items.firstIndex { if case .card(let c) = $0 { c.id == tip } else { false } }
                XCTAssertNotNil(cardIndex, "\(l.id) \(q.id): card \(tip) missing")
                if let ci = cardIndex {
                    XCTAssertLessThan(ci, i, "\(l.id) \(q.id) comes before its card")
                    if case .card(let c) = l.items[ci] {
                        XCTAssertTrue(c.body.localizedCaseInsensitiveContains(key), "\(l.id) \(q.id): '\(key)' not in card \(tip)")
                    }
                }
            }
        }
    }

    func testStarterUnitsAreGentle() {
        for u in Curriculum.units.prefix(2) {
            for l in u.lessons { for t in l.taps { XCTAssertEqual(t.spec.tolerance, .starter, "\(l.id)") } }
        }
    }

    func testUnlocking() {
        let first = Curriculum.allLessons[0].id, second = Curriculum.allLessons[1].id
        XCTAssertTrue(Curriculum.isUnlocked(first, passed: []))
        XCTAssertFalse(Curriculum.isUnlocked(second, passed: []))
        XCTAssertTrue(Curriculum.isUnlocked(second, passed: [first]))
    }

    func testWeakSpots() {
        let passed = Set(Curriculum.allLessons.prefix(12).map(\.id))
        let l = Curriculum.weakSpots(averages: [.pulse: 90, .steady: 40, .subdivision: 60], passed: passed)
        XCTAssertNotNil(l)
        XCTAssertTrue(l!.taps.contains { $0.skill == .steady })
    }
}

final class RankTests: XCTestCase {
    func testRanks() {
        XCTAssertEqual(Rank.forXP(0).title, "Toe Tapper I")
        XCTAssertEqual(Rank.forXP(2800).title, "Riddim Legend")
        XCTAssertEqual(Rank.forXP(2800).xpToNext, nil)
        XCTAssertGreaterThan(Rank.forXP(260).level, Rank.forXP(240).level)
    }

    /// The top should take roughly three times the whole path.
    func testTopIsAboutThreePaths() {
        let path = Curriculum.allLessons.count * XP.forLesson(score: 85, passed: true)
        let ratio = Double(Tier.legend.minXP) / Double(path)
        XCTAssertGreaterThan(ratio, 2.2)
        XCTAssertLessThan(ratio, 4.5)
    }
}

final class MusicTests: XCTestCase {
    /// 30 s of music without anything that sounds like a click, and fast enough for real time.
    func testMusicIsSmoothAndFast() {
        var m = RiddimMusic(sampleRate: 44_100)
        var prev: Float = 0, maxJump: Float = 0, peak: Float = 0
        let start = Date()
        for _ in 0..<(44_100 * 30) {
            let (l, _) = m.next()
            maxJump = max(maxJump, abs(l - prev)); peak = max(peak, abs(l)); prev = l
        }
        let elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(maxJump, 0.2, "click-like jump")
        XCTAssertGreaterThan(peak, 0.05, "silent")
        XCTAssertLessThan(elapsed, 15, "slower than real time")
    }
}

final class SequencerTests: XCTestCase {
    func testPlaysEventsAtTheirFrameAndFinishes() {
        var seq = Sequencer(sampleRate: 8000)
        let a = Arranger.exercise(TapSpec("pulse", bpm: 120, guide: 2), sampleRate: 8000)!
        seq.load(a)
        var buf = [Float](repeating: 0, count: 256)
        var firstSound: Int?
        var total = 0
        while seq.playing && total < a.length + 1000 {
            buf.withUnsafeMutableBufferPointer { seq.render(into: $0.baseAddress!, count: 256) }
            if firstSound == nil, let i = buf.firstIndex(where: { abs($0) > 0.001 }) { firstSound = total + i }
            total += 256
        }
        XCTAssertLessThanOrEqual(firstSound ?? 99, 2)
        XCTAssertTrue(seq.finished)
        XCTAssertLessThanOrEqual(buf.map(abs).max() ?? 0, 1)
    }

    func testLoopKeepsPositionOnTempoChange() {
        var seq = Sequencer(sampleRate: 8000)
        let r = Library.rhythm("son32")!
        seq.load(Arranger.loop(r, bpm: 90, sampleRate: 8000))
        var buf = [Float](repeating: 0, count: 1000)
        buf.withUnsafeMutableBufferPointer { seq.render(into: $0.baseAddress!, count: 1000) }
        let before = Double(seq.frame) / Double(Arranger.loop(r, bpm: 90, sampleRate: 8000).length)
        let faster = Arranger.loop(r, bpm: 120, sampleRate: 8000)
        seq.load(faster, keepPosition: true)
        XCTAssertEqual(Double(seq.frame) / Double(faster.length), before, accuracy: 0.01)
    }
}
