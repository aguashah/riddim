import RiddimCore
import SwiftUI

/// One tapping exercise: get-ready card → count-in → tap along (dots fall into the hit line) → on your own → score.
struct TapExerciseView: View {
    let title: String
    let instructions: String
    let spec: TapSpec
    var autoStart = false
    var continueLabel = "Continue"
    let onDone: (TapReport) -> Void

    private enum Phase: Equatable { case ready, running, done(TapReport) }
    @State private var phase: Phase = .ready
    @State private var arrangement: Arrangement?
    @State private var taps: [Double] = []
    @State private var judged: [Int: Judgement] = [:]
    @State private var feedback: (Judgement, Double)?
    @State private var feedbackID = 0
    @State private var musicToken: UUID?
    @State private var shownScore = 0
    /// True once the engine is actually playing this run (guards "Play again" against the last run's finished flag).
    @State private var armed = false
    @State private var runID = 0

    private var rhythm: Rhythm? { Library.rhythm(spec.rhythmID) }
    private var tolerance: Tolerance { spec.tolerance.clamped(minGap: arrangement?.minGap ?? 1) }

    var body: some View {
        VStack(spacing: 0) {
            switch phase {
            case .ready: ready.transition(.opacity)
            case .running: running.transition(.opacity)
            case .done(let r): result(r).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: phaseKey)
        .onAppear {
            #if DEBUG
            if DebugArgs.has("-autoPlay") { start() }
            #endif
            if autoStart { start() }
        }
        .onDisappear {
            if phase == .running { RhythmEngine.shared.stop() }
            Music.shared.leave(musicToken); musicToken = nil
        }
    }

    private var phaseKey: Int { switch phase { case .ready: 0; case .running: 1; case .done: 2 } }

    // MARK: Ready

    private var ready: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer(minLength: 10)
            Text(title).font(.rd(30, .heavy)).foregroundStyle(.white).rise(0.02)
            Text(instructions).font(.rd(17, .semibold)).foregroundStyle(Color.rdTextDim)
                .fixedSize(horizontal: false, vertical: true).rise(0.08)
            if spec.soloCycles > 0 || spec.echo {
                Label(spec.echo ? "Listen for one cycle, then tap it back straight away. A countdown tells you when it's your turn."
                                : "When the dots stop, don't stop! Keep tapping right through. A countdown warns you just before.",
                      systemImage: "info.circle.fill")
                    .font(.rd(14, .bold)).foregroundStyle(Color.rdOrange)
                    .fixedSize(horizontal: false, vertical: true).rise(0.11)
            }
            if let r = rhythm {
                HStack(spacing: 8) {
                    Pill(text: "\(spec.bpm) BPM", icon: "metronome.fill")
                    Pill(text: r.meter, icon: "music.note")
                    if spec.echo { Pill(text: "Call & response", icon: "arrow.triangle.2.circlepath", color: .rdGold) }
                    else if spec.soloCycles > 0 { Pill(text: "Solo at the end", icon: "person.fill", color: .rdOrange) }
                }
                .rise(0.14)
                Necklace(rhythm: r, line: Arranger.line(spec.tap, of: r).steps, size: 220)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .rise(0.2)
            }
            Spacer()
            if AudioSession.isBluetooth && !(UserDefaults.standard.bool(forKey: "btWarned")) {
                Label("Bluetooth headphones add delay. Calibrate on the Me tab, or use the speaker or wired headphones.",
                      systemImage: "headphones")
                    .font(.rd(13, .bold)).foregroundStyle(Color.rdOrange).fixedSize(horizontal: false, vertical: true)
            }
            Button { start() } label: { Label("Play", systemImage: "play.fill") }
                .buttonStyle(.chunky)
                .rise(0.28)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 12)
    }

    // MARK: Running

    private var running: some View {
        TimelineView(.animation) { tl in
            let now = RhythmEngine.shared.playhead() ?? -1
            VStack(spacing: 18) {
                statusLine(now)
                    .padding(.top, 20)
                if let a = arrangement {
                    SectionBar(arrangement: a, now: now)
                        .padding(.horizontal, Metrics.gutter)
                    Lane(arrangement: a, now: now, judged: judged, tolerance: tolerance)
                        .frame(height: 120)
                        .padding(.horizontal, Metrics.gutter)
                    BeatDots(arrangement: a, rhythm: rhythm, now: now)
                }
                feedbackView
                Spacer()
                TapPad(size: 250, flash: feedback.map { color(for: $0.0) }) { ts in tap(ts) }
                    .padding(.bottom, 26)
            }
            .frame(maxWidth: .infinity)
        }
        .task(id: runID) { await watch() }
    }

    private func statusLine(_ now: Double) -> some View {
        let (big, small) = status(now)
        let urgent = countdown(now) != nil || arrangement?.section(at: now).map { [.solo, .response].contains($0.kind) && now - $0.start < 1.5 } == true
        return VStack(spacing: 6) {
            Text(big).font(.rd(urgent ? 40 : 30, .heavy)).foregroundStyle(urgent ? Color.rdOrange : .white)
                .contentTransition(.numericText())
                .id(big)
                .transition(.opacity.combined(with: .offset(y: 8)))
            Text(small).font(.rd(15, .bold)).foregroundStyle(Color.rdTextDim)
        }
        .animation(.easeOut(duration: 0.3), value: big)
    }

    private func status(_ now: Double) -> (String, String) {
        guard let a = arrangement, now >= 0, let s = a.section(at: now) else { return ("Get ready", " ") }
        let what = rhythm.map { spec.tap == .rhythm ? $0.tapName : "the line" } ?? "the beat"
        if let n = countdown(now) {
            let next = a.sections.first { $0.start >= s.end - 0.001 }
            return ("\(n)", next?.kind == .response ? "Your turn in…" : "On your own in… keep tapping!")
        }
        switch s.kind {
        case .countIn:
            let clicks = a.events.filter { Double($0.frame) / a.sampleRate < s.end }.count
            let passed = a.events.filter { Double($0.frame) / a.sampleRate <= now && Double($0.frame) / a.sampleRate < s.end }.count
            return (passed == 0 ? "Get ready" : "\(max(1, clicks - passed + 1))", "Count-in")
        case .guide: return ("Tap \(what)", spec.soloCycles > 0 ? "Then keep it going yourself" : "Follow the dots")
        case .solo: return ("Keep going!", spec.solo == .silent ? "Don't stop: the beat is still there, in your head" : "Don't stop: your part dropped out, you play it")
        case .call: return ("Listen…", "Then play it back")
        case .response: return ("Your turn!", "Play back what you just heard")
        case .ending: return ("Done!", " ")
        }
    }

    /// Beats left before the part you play on your own (solo or response), when it's close. nil otherwise.
    private func countdown(_ now: Double) -> Int? {
        guard let a = arrangement, let r = rhythm, let s = a.section(at: now), s.kind == .guide || s.kind == .call,
              let next = a.sections.first(where: { $0.start >= s.end - 0.001 }), next.kind == .solo || next.kind == .response
        else { return nil }
        let beat = a.stepSeconds * Double(r.stepsPerBeat)
        let n = Int(((next.start - now) / beat).rounded(.up))
        return (1...4).contains(n) && next.start - now <= 4.5 ? n : nil
    }

    @ViewBuilder private var feedbackView: some View {
        Group {
            if let (j, off) = feedback {
                VStack(spacing: 2) {
                    Text(j == .miss ? "Off" : j.word).font(.rd(24, .heavy)).foregroundStyle(color(for: j))
                    Text(j == .perfect ? "spot on" : (off < 0 ? "\(Int((-off * 1000).rounded())) ms early" : "\(Int((off * 1000).rounded())) ms late"))
                        .font(.rd(13, .bold)).foregroundStyle(Color.rdTextDim)
                }
                .id(feedbackID)
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            } else {
                Text(" ").font(.rd(24, .heavy))
            }
        }
        .frame(height: 50)
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: feedbackID)
    }

    private func color(for j: Judgement) -> Color {
        switch j {
        case .perfect: .rdGreen
        case .good: .rdAccentLight
        case .ok: .rdOrange
        case .miss: .rdRed
        }
    }

    // MARK: Logic

    private func start() {
        guard let a = Arranger.exercise(spec, sampleRate: RhythmEngine.shared.sampleRate) else { return }
        if musicToken == nil { musicToken = Music.shared.enter(.tapping) }
        RhythmEngine.shared.stop()
        arrangement = a
        taps = []; judged = [:]; feedback = nil
        armed = false
        runID += 1
        let run = runID
        SFX.play(.start)
        phase = .running
        // Let the start sound clear before the count-in.
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard run == runID, phase == .running else { return }
            RhythmEngine.shared.play(a)
            armed = true
        }
    }

    private func tap(_ timestamp: TimeInterval) {
        guard armed, let a = arrangement, let t = RhythmEngine.shared.time(ofTouch: timestamp) else { return }
        taps.append(t)
        // Live judgement against the nearest target still free.
        let tol = tolerance
        var best: Int?
        var bestD = Double.infinity
        for (i, target) in a.targets.enumerated() where judged[i] == nil {
            let d = abs(t - target.time)
            if d < bestD { bestD = d; best = i }
            if target.time > t + 1 { break }
        }
        if let b = best, bestD <= tol.ok {
            let j = Judgement.of(offset: t - a.targets[b].time, tol)
            judged[b] = j
            feedback = (j, t - a.targets[b].time)
        } else if let first = a.targets.first, t > first.time - tol.ok * 2 {
            feedback = (.miss, best.map { t - a.targets[$0].time } ?? 0)
        }
        feedbackID += 1
    }

    /// Polls the engine until the arrangement has played out, then scores.
    private func watch() async {
        guard phase == .running else { return }
        #if DEBUG
        var faked = Set<Int>()
        #endif
        while phase == .running {
            try? await Task.sleep(for: .milliseconds(40))
            guard armed, let a = arrangement else { continue }
            let now = RhythmEngine.shared.playhead() ?? 0
            #if DEBUG
            if DebugArgs.has("-fakeTaps") {
                for (i, target) in a.targets.enumerated() where target.time < now && !faked.contains(i) {
                    faked.insert(i)
                    if i % 9 != 4 { taps.append(target.time + Double.random(in: -0.05...0.04)); judged[i] = .good }
                }
            }
            #endif
            // Mark targets that went by untouched.
            for (i, target) in a.targets.enumerated() where judged[i] == nil && target.time + tolerance.ok < now { judged[i] = .miss }
            if RhythmEngine.shared.isFinished || now > a.duration + 0.3 { finish(); return }
        }
    }

    private func finish() {
        guard let a = arrangement else { return }
        RhythmEngine.shared.stop()
        let r = TimingScorer.score(targets: a.targets, taps: taps, tolerance: spec.tolerance, minGap: a.minGap)
        Music.shared.leave(musicToken); musicToken = nil
        shownScore = 0
        phase = .done(r)
        if r.score >= 70 { SFX.play(.correct); Haptics.success() } else if r.score >= 40 { SFX.play(.almost); Haptics.warning() } else { SFX.play(.wrong); Haptics.error() }
        withAnimation(.easeOut(duration: 0.9).delay(0.15)) { shownScore = r.score }
    }

    // MARK: Result

    private func result(_ r: TapReport) -> some View {
        let color: Color = r.score >= 70 ? .rdAccent : (r.score >= 40 ? .rdGold : .rdRed)
        let headline = r.score >= 90 ? "Spot on!" : r.score >= 70 ? "Nice!" : r.score >= 40 ? "Getting there" : "Try again"
        return VStack(spacing: 18) {
            Spacer()
            Text("\(shownScore)").font(.system(size: 88, weight: .heavy, design: .rounded)).foregroundStyle(color)
                .contentTransition(.numericText())
            Text(headline).font(.rd(30, .heavy)).foregroundStyle(.white).rise(0.05)
            HStack(spacing: 10) {
                statTile("\(r.perfects)", "perfect", .rdGreen)
                statTile("\(r.hits)/\(r.judgements.count)", "hit", .rdAccentLight)
                statTile(r.hits > 0 ? "±\(Int((r.meanError * 1000).rounded()))" : "–", "ms off", .rdOrange)
            }
            .padding(.horizontal, Metrics.gutter)
            .rise(0.12)
            if let s = r.soloScore, spec.soloCycles > 0 || spec.echo {
                Text(spec.echo ? "Call & response: \(s)" : "On your own: \(s)").font(.rd(16, .heavy)).foregroundStyle(Color.rdAccentLight).rise(0.18)
            }
            if let tip = TimingScorer.tendency(r) {
                Label(tip, systemImage: "lightbulb.fill").font(.rd(15, .bold)).foregroundStyle(Color.rdTextDim)
                    .multilineTextAlignment(.center).padding(.horizontal, 30).rise(0.22)
            }
            if r.extras > 2 {
                Text("\(r.extras) extra taps cost a little. Only tap where a dot is.").font(.rd(13, .semibold)).foregroundStyle(Color.rdTextFaint)
            }
            Spacer()
            VStack(spacing: 10) {
                Button(continueLabel) { onDone(r) }.buttonStyle(.chunky)
                Button("Play again") { start() }.buttonStyle(.chunky(.secondary))
            }
            .padding(.horizontal, Metrics.gutter).padding(.bottom, 12)
            .rise(0.3)
        }
    }

    private func statTile(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.rd(22, .heavy)).foregroundStyle(color)
            Text(label).font(.rd(11, .heavy)).textCase(.uppercase).tracking(0.8).foregroundStyle(Color.rdTextDim)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.rdCard))
    }
}

/// Dots slide in from the right and should be tapped as they cross the hit line.
struct Lane: View {
    let arrangement: Arrangement
    let now: Double
    let judged: [Int: Judgement]
    let tolerance: Tolerance

    var body: some View {
        Canvas { ctx, size in
            let hitX: CGFloat = 54
            let ahead = 2.0
            let pps = (size.width - hitX) / ahead
            let midY = size.height / 2
            // Track.
            let track = Path(roundedRect: CGRect(x: 0, y: midY - 30, width: size.width, height: 60), cornerRadius: 30)
            ctx.fill(track, with: .color(Color.rdCard))
            // Perfect zone around the hit line, the same width as full credit.
            let zone = CGFloat(tolerance.perfect) * pps
            ctx.fill(Path(roundedRect: CGRect(x: hitX - zone, y: midY - 30, width: zone * 2, height: 60), cornerRadius: 8),
                     with: .color(Color.rdAccent.opacity(0.18)))
            ctx.fill(Path(roundedRect: CGRect(x: hitX - 2, y: midY - 38, width: 4, height: 76), cornerRadius: 2), with: .color(.white.opacity(0.9)))

            let section = arrangement.section(at: now)
            let hidden = section?.kind == .solo || section?.kind == .response
            for (i, t) in arrangement.targets.enumerated() {
                let dt = t.time - now
                guard dt > -0.6, dt < ahead + 0.1 else { continue }
                let j = judged[i]
                // Hidden targets only show once you've hit them.
                if !t.visible && j == nil { continue }
                if !t.visible, let j, j == .miss { continue }
                let x = hitX + CGFloat(dt) * pps
                let r: CGFloat = j == nil ? 17 : 14
                let color: Color = switch j {
                case nil: .rdAccent
                case .perfect: .rdGreen
                case .good: .rdAccentLight
                case .ok: .rdOrange
                case .miss: .rdRed.opacity(0.5)
                }
                let rect = CGRect(x: x - r, y: midY - r, width: r * 2, height: r * 2)
                if j == nil { ctx.fill(Path(ellipseIn: rect.offsetBy(dx: 0, dy: 3)), with: .color(Color.rdAccentDark)) }
                ctx.fill(Path(ellipseIn: rect), with: .color(color))
            }
            if hidden {
                let text = Text(section?.kind == .response ? "from memory" : "keep tapping").font(.rd(13, .heavy)).foregroundColor(Color.rdTextFaint)
                ctx.draw(text, at: CGPoint(x: size.width * 0.62, y: midY))
            }
        }
    }
}

/// Where you are in the cycle: one dot per beat group, lit as the beat passes. Hidden while you play on your own.
struct BeatDots: View {
    let arrangement: Arrangement
    let rhythm: Rhythm?
    let now: Double

    var body: some View {
        let kind = arrangement.section(at: now)?.kind
        let hide = kind == .solo || kind == .ending || kind == nil
        HStack(spacing: 10) {
            if let r = rhythm {
                let starts = kind == .countIn ? countInStarts(r) : r.groupStarts
                ForEach(Array(starts.enumerated()), id: \.offset) { i, _ in
                    Circle()
                        .fill(i == current(r, starts) ? (i == 0 ? Color.white : Color.rdAccent) : Color.rdCardRaised)
                        .frame(width: i == 0 ? 16 : 12, height: i == 0 ? 16 : 12)
                }
            }
        }
        .frame(height: 18)
        .opacity(hide ? 0 : 1)
        .animation(.easeOut(duration: 0.2), value: hide)
    }

    private func countInStarts(_ r: Rhythm) -> [Int] {
        let count = arrangement.sections.first.map { $0.end } ?? 0
        let clicks = arrangement.events.filter { Double($0.frame) / arrangement.sampleRate < count }.count
        return Array(0..<max(1, clicks))
    }

    private func current(_ r: Rhythm, _ starts: [Int]) -> Int {
        guard let s = arrangement.section(at: now) else { return -1 }
        let into = now - s.start
        if s.kind == .countIn {
            let clicks = arrangement.events.filter { Double($0.frame) / arrangement.sampleRate < s.end }
                .map { Double($0.frame) / arrangement.sampleRate }
            return (clicks.lastIndex { $0 <= now }) ?? -1
        }
        let step = Int(into / arrangement.stepSeconds) % max(1, r.steps)
        return (starts.lastIndex { $0 <= step }) ?? 0
    }
}

/// The exercise at a glance: grey count-in, accent "with help", orange "on your own", and where you are now.
struct SectionBar: View {
    let arrangement: Arrangement
    let now: Double

    var body: some View {
        let parts = arrangement.sections.filter { $0.kind != .ending }
        let total = max(0.001, (parts.last?.end ?? 1) - (parts.first?.start ?? 0))
        let hasSolo = parts.contains { $0.kind == .solo || $0.kind == .response }
        VStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) {
                        ForEach(Array(parts.enumerated()), id: \.offset) { _, p in
                            Capsule().fill(color(p.kind).opacity(now >= p.end ? 0.45 : 1))
                                .frame(width: max(2, geo.size.width * (p.end - p.start) / total - 2))
                        }
                    }
                    Circle().fill(.white).frame(width: 14, height: 14)
                        .offset(x: max(0, min(geo.size.width - 14, geo.size.width * (now - (parts.first?.start ?? 0)) / total - 7)))
                }
            }
            .frame(height: 14)
            if hasSolo {
                HStack(spacing: 14) {
                    legend(.rdAccent, arrangement.sections.contains { $0.kind == .call } ? "listen" : "with help")
                    legend(.rdOrange, arrangement.sections.contains { $0.kind == .call } ? "your turn" : "on your own")
                    Spacer()
                }
            }
        }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(t).font(.rd(11, .heavy)).textCase(.uppercase).tracking(0.6).foregroundStyle(Color.rdTextDim)
        }
    }

    private func color(_ k: RiddimCore.Section.Kind) -> Color {
        switch k {
        case .countIn, .ending: .rdCardRaised
        case .guide, .call: .rdAccent
        case .solo, .response: .rdOrange
        }
    }
}
