import Foundation

/// The lesson path. Read → quiz → do: every quiz names the card that taught its answer (checked by a unit test).
enum Content {
    // MARK: Builders

    static func card(_ id: String, _ title: String, _ body: String, listen: String? = nil) -> Item {
        .card(InfoCard(id: id, title: title, body: body, listen: listen))
    }

    static func quiz(_ id: String, _ q: String, _ options: [String], _ answer: Int, tip: String?, key: String?, listen: String? = nil) -> Item {
        .quiz(Quiz(id: id, question: q, options: options, answer: answer, tip: tip, key: key, listen: listen))
    }

    /// A tapping exercise sized in seconds rather than cycles, so short and long rhythms take a similar time.
    static func tap(_ id: String, _ title: String, _ text: String, _ rid: String, _ bpm: Int, tap line: TapLine = .rhythm,
                    guide: Double = 16, solo: Double = 0, mode: SoloMode = .muteTapLine, lane: Bool = true, echo: Bool = false,
                    click: Bool = false, tol: Tolerance = .normal, skill: Skill) -> Item {
        let cycle: Double = Library.rhythm(rid).map { Double($0.steps) * $0.stepSeconds(bpm: Double(bpm)) } ?? 2
        let g = echo ? max(3, Int((guide / (2 * cycle)).rounded(.up))) : max(2, Int((guide / cycle).rounded(.up)))
        let s = solo > 0 ? max(1, Int((solo / cycle).rounded(.up))) : 0
        let spec = TapSpec(rid, bpm: bpm, tap: line, guide: g, solo: s, mode: mode, lane: lane, echo: echo, click: click, tolerance: tol)
        return .tap(TapExercise(id: id, title: title, instructions: text, spec: spec, skill: skill))
    }

    static func lesson(_ id: String, _ title: String, _ goal: String, _ symbol: String, checkpoint: Bool = false, starter: Bool = false,
                       tip: String? = nil, _ items: [Item]) -> Lesson {
        Lesson(id: id, title: title, goal: goal, symbol: symbol, items: items, isCheckpoint: checkpoint, isStarter: starter, tip: tip)
    }

    /// The standard rhythm lesson: meet it, learn to count it, a quiz, tap it slowly, then up to speed with the line dropping out.
    static func rhythmLesson(_ id: String, _ rid: String, title: String? = nil, goal: String, quiz q: (String, [String], Int, String),
                             slow: Int, normal: Int, tol: Tolerance = .normal, skill: Skill, line: TapLine = .rhythm,
                             starter: Bool = false, extra: [Item] = []) -> Lesson {
        guard let r = Library.rhythm(rid) else { return lesson(id, title ?? rid, goal, "questionmark", []) }
        let what = line == .rhythm ? r.tapName : "the line"
        let items: [Item] = [
            card("about", "\(r.flag)  \(r.name)", r.about, listen: rid),
            card("count", "How to count it", "Count: \(r.counting).\n\nYou'll tap \(r.tapName).\n\nDid you know? \(r.fact)", listen: rid),
            quiz("q1", q.0, q.1, q.2, tip: q.3.hasPrefix("count:") ? "count" : "about", key: q.3.replacingOccurrences(of: "count:", with: "")),
            tap("slow", "Slowly first", "Tap \(what) with the groove. Follow the dots.", rid, slow, tap: line, guide: 18, tol: tol, skill: skill),
        ] + extra + [
            tap("groove", "Up to speed", "Tap \(what). Near the end it drops out of the mix: keep it going yourself.", rid, normal,
                tap: line, guide: 12, solo: 8, tol: tol, skill: skill),
        ]
        return lesson(id, title ?? r.name, goal, r.region.symbol, starter: starter, items)
    }

    static func rhythmCard(_ id: String, _ rid: String) -> Item {
        guard let r = Library.rhythm(rid) else { return card(id, rid, "") }
        return card(id, "\(r.flag)  \(r.name)", "\(r.about)\n\nCount: \(r.counting).", listen: rid)
    }

    // MARK: Units

    static let units: [LessonUnit] = [unit1, unit2, unit3, unit4, unit5, unit6, unit7, unit8]

    static let s = Tolerance.starter

    static let unit1 = LessonUnit(id: 1, title: "Find the Pulse", subtitle: "Feel the beat and tap with it", symbol: "metronome.fill", lessons: [
        lesson("u1l1", "What's a beat?", "Tap along with a steady click.", "metronome.fill", starter: true,
               tip: "Tap anywhere on the big pad. Timing is all that counts, not how hard you tap.", [
            card("beat", "The beat", "Music has a heartbeat called the beat, or pulse: the steady thing you nod your head to. Every rhythm in this app, from Cuba to India, sits on top of a pulse.", listen: "pulse"),
            card("tempo", "Tempo", "How fast the beat goes is the tempo, counted in beats per minute (BPM). 60 BPM is one beat every second, like a clock. 120 BPM is twice as fast."),
            quiz("q1", "What does BPM measure?", ["How loud the music is", "How fast the beat goes", "How many instruments play"], 1, tip: "tempo", key: "beats per minute"),
            tap("t1", "Tap the beat", "Tap the pad on every click. The first few clicks are a count-in, then the dots show you when.", "pulse", 80, tol: s, skill: .pulse),
        ]),
        lesson("u1l2", "Fast & slow", "Stay with the beat at different tempos.", "hare.fill", starter: true, [
            card("slow", "Slow is harder", "It sounds odd, but slow tempos are harder: the gaps are long and your mind wanders. Feel the beat in your body, not just your fingers. A small nod helps."),
            quiz("q1", "Which is usually harder to keep steady?", ["A slow tempo", "A fast tempo"], 0, tip: "slow", key: "slow tempos are harder"),
            tap("t1", "Faster", "Tap every click at 104 BPM.", "pulse", 104, tol: s, skill: .pulse),
            tap("t2", "Slower", "Now 66 BPM. Nod your head to fill the gaps.", "pulse", 66, tol: s, skill: .pulse),
        ]),
        lesson("u1l3", "Counting to four", "Feel where the bar starts.", "4.circle.fill", starter: true, [
            card("bars", "Bars and the downbeat", "Beats come in groups called bars. Most music counts four: 1 2 3 4, 1 2 3 4. Beat 1 is the downbeat, the strongest one. Listen for the higher click on 1.", listen: "pulse"),
            quiz("q1", "What is beat 1 of a bar called?", ["The downbeat", "The offbeat", "The backbeat"], 0, tip: "bars", key: "downbeat"),
            tap("t1", "Count out loud", "Tap every beat and say 1 2 3 4 out loud.", "pulse", 90, tol: s, skill: .pulse),
            tap("t2", "Just the ones", "Tap only beat 1, the downbeat. Count 2 3 4 in your head.", "pulse", 100, tap: .steps([0]), guide: 20, tol: s, skill: .pulse),
        ]),
        lesson("u1l4", "Your inner clock", "Keep the beat going when the click stops.", "timer", starter: true, [
            card("clock", "Your inner clock", "Good musicians don't chase the click, they carry the beat inside. Here the click stops after a few bars: keep tapping as if it were still there. The real beat keeps running in secret, and you'll see how close you stayed."),
            quiz("q1", "When the click stops, you should…", ["Stop and wait", "Keep tapping at the same speed", "Speed up to fill the silence"], 1, tip: "clock", key: "keep tapping"),
            tap("t1", "First solo", "Tap with the click. When it stops, keep going.", "pulse", 84, guide: 9, solo: 8, mode: .silent, tol: s, skill: .steady),
            tap("t2", "Longer solo", "Same again, with a longer silence.", "pulse", 100, guide: 7, solo: 12, mode: .silent, tol: s, skill: .steady),
        ]),
        lesson("u1l5", "Waltz time", "Count in threes, Vienna style.", "music.note.house.fill", starter: true, [
            rhythmCard("waltz", "waltz"),
            quiz("q1", "How many beats are in a waltz bar?", ["Two", "Three", "Four"], 1, tip: "waltz", key: "counts in threes"),
            tap("t1", "Oom pah pah", "Tap all three beats: 1 2 3, 1 2 3.", "waltz", 96, tap: .beats, tol: s, skill: .pulse),
            tap("t2", "Only the oom", "Tap only the 'oom' on 1. Feel 2 and 3 go by.", "waltz", 120, guide: 14, solo: 6, tol: s, skill: .pulse),
        ]),
        lesson("u1c", "Checkpoint: Pulse", "Show you can find and keep a beat.", "trophy.fill", checkpoint: true, [
            tap("t1", "Steady", "Tap every beat.", "pulse", 112, lane: false, tol: s, skill: .pulse),
            tap("t2", "Inner clock", "Keep going through the silence.", "pulse", 92, guide: 7, solo: 12, mode: .silent, tol: s, skill: .steady),
            quiz("q1", "A waltz counts in…", ["Twos", "Threes", "Fours"], 1, tip: nil, key: nil),
            tap("t3", "Waltz", "Tap all three beats.", "waltz", 132, tap: .beats, lane: false, tol: s, skill: .pulse),
        ]),
    ])

    static let unit2 = LessonUnit(id: 2, title: "Split the Beat", subtitle: "Eighths, offbeats, triplets and swing", symbol: "square.split.2x1.fill", lessons: [
        lesson("u2l1", "Eighth notes", "Split every beat in two.", "square.split.2x1.fill", starter: true, [
            rhythmCard("e", "eighths"),
            quiz("q1", "How do you count eighth notes?", ["1 & 2 & 3 & 4 &", "1 2 3 4", "1-trip-let 2-trip-let"], 0, tip: "e", key: "1 & 2 & 3 & 4 &"),
            tap("t1", "Ones and ands", "Tap every eighth note.", "eighths", 60, tol: s, skill: .subdivision),
            tap("t2", "Keep splitting", "When the hi-hat stops, keep the eighths going over the click.", "eighths", 76, guide: 10, solo: 8, mode: .clickOnly, tol: s, skill: .subdivision),
        ]),
        lesson("u2l2", "The offbeat", "Tap between the beats.", "arrow.left.and.right", starter: true, [
            rhythmCard("off", "offbeats"),
            quiz("q1", "Where is the offbeat?", ["On beat 1", "On the & between the beats", "On every beat"], 1, tip: "off", key: "the & between the beats"),
            tap("t1", "Only the &s", "Tap only the 'and' between the clicks.", "offbeats", 72, tol: s, skill: .syncopation),
            tap("t2", "Hold the offbeat", "The guitar drops out after a while. Keep tapping the &s against the click.", "offbeats", 84, guide: 10, solo: 8, tol: s, skill: .syncopation),
        ]),
        rhythmLesson("u2l3", "backbeat", goal: "Clap on 2 and 4 like a gospel choir.",
                     quiz: ("Where does the snare play in a backbeat?", ["On 1 and 3", "On 2 and 4", "On every &"], 1, "beats 2 and 4"),
                     slow: 80, normal: 96, tol: s, skill: .pulse, starter: true),
        lesson("u2l4", "Threes", "Triplets and the Irish jig.", "3.circle.fill", starter: true, [
            rhythmCard("trip", "triplets"),
            rhythmCard("jig", "jig"),
            quiz("q1", "How is a bar of 6/8 grouped?", ["Two beats of three", "Three beats of two", "Six even beats, no groups"], 0, tip: "jig", key: "two beats per bar, each split into three"),
            tap("t1", "Triplets", "Tap all three parts of every beat: tri-po-let.", "triplets", 56, tol: s, skill: .subdivision),
            tap("t2", "Jig", "Tap every pulse of the jig, feeling two big beats.", "jig", 88, guide: 12, solo: 6, mode: .clickOnly, tol: s, skill: .subdivision),
        ]),
        rhythmLesson("u2l5", "swing", goal: "Make your eighths go long-short.",
                     quiz: ("In swing, pairs of notes feel…", ["Long-short", "Short-long", "Perfectly even"], 0, "long-short"),
                     slow: 90, normal: 116, tol: s, skill: .syncopation, starter: true),
        lesson("u2c", "Checkpoint: Split", "Eighths, offbeats, backbeat and swing.", "trophy.fill", checkpoint: true, [
            tap("t1", "Eighths", "Tap every eighth.", "eighths", 84, guide: 10, solo: 6, mode: .clickOnly, lane: false, tol: s, skill: .subdivision),
            tap("t2", "Offbeats", "Only the &s.", "offbeats", 92, guide: 10, solo: 6, lane: false, tol: s, skill: .syncopation),
            quiz("q1", "Which instrument keeps time in jazz swing?", ["The ride cymbal", "The tuba", "The triangle"], 0, tip: nil, key: nil),
            tap("t3", "Backbeat", "Snare on 2 and 4.", "backbeat", 104, guide: 10, solo: 6, lane: false, tol: s, skill: .pulse),
            tap("t4", "Swing", "Ding, ding-ga ding.", "swing", 126, guide: 12, solo: 6, lane: false, tol: s, skill: .syncopation),
        ]),
    ])

    static let unit3 = LessonUnit(id: 3, title: "Keep It Steady", subtitle: "Your inner clock against the real one", symbol: "timer", lessons: [
        lesson("u3l1", "Don't rush", "Stay steady when nobody's helping.", "tortoise.fill", [
            card("rush", "Rushing and dragging", "Almost everyone speeds up when the music stops or gets exciting. That's called rushing. The opposite, slowing down, is dragging. After every solo, Riddim tells you which way you drifted."),
            quiz("q1", "Speeding up without meaning to is called…", ["Dragging", "Rushing", "Swinging"], 1, tip: "rush", key: "rushing"),
            tap("t1", "Medium solo", "Tap with the click, then keep going alone.", "pulse", 90, guide: 7, solo: 14, mode: .silent, lane: false, skill: .steady),
            tap("t2", "Fast solo", "Same at 120. Fast tempos tempt you to rush.", "pulse", 120, guide: 6, solo: 14, mode: .silent, lane: false, skill: .steady),
        ]),
        lesson("u3l2", "Slow & deep", "Fill long gaps by counting inside.", "moon.fill", [
            card("sub", "Count the gaps", "At 60 BPM a beat lasts a whole second. Fill the space by counting 'one-and-two-and' in your head. Subdividing in your head is the secret weapon of every drummer."),
            quiz("q1", "What helps most at slow tempos?", ["Subdividing in your head", "Tapping harder", "Waiting for the next click"], 0, tip: "sub", key: "Subdividing in your head"),
            tap("t1", "Sixty", "One beat per second. Count the 'and' silently.", "pulse", 60, guide: 10, solo: 14, mode: .silent, lane: false, skill: .steady),
            tap("t2", "Slow eighths", "Tap the beats while the hi-hat plays eighths, then on your own.", "eighths", 58, tap: .beats, guide: 10, solo: 12, mode: .silent, skill: .steady),
        ]),
        lesson("u3l3", "Gap trainer", "Lose the click, find it again.", "rectangle.split.3x1.fill", [
            card("gap", "The gap trainer", "Musicians practise with a gap trainer: a few bars with the click, a few bars without. When the click comes back, you know straight away whether you stayed on it. You'll find one in the Grooves tab too."),
            quiz("q1", "What does a gap trainer do?", ["Plays some bars with the click and some without", "Tunes your drums", "Makes the click louder"], 0, tip: "gap", key: "a few bars with the click, a few bars without"),
            tap("t1", "Short gaps", "Keep the beat through the silence.", "pulse", 100, guide: 5, solo: 10, mode: .silent, lane: false, skill: .steady),
            tap("t2", "Long gap", "A long one now. Stay calm.", "pulse", 80, guide: 6, solo: 18, mode: .silent, lane: false, skill: .steady),
        ]),
        lesson("u3l4", "Hold your part", "Keep your line while the band plays on.", "person.3.fill", [
            card("part", "Holding a part", "In a band, everyone has a part. When yours goes quiet in the mix, it still has to stay locked to the others. Listen to the rest of the groove to stay in place."),
            quiz("q1", "When your part drops out of the mix, you should…", ["Stop playing", "Listen to the rest of the groove and stay locked", "Play louder"], 1, tip: "part", key: "Listen to the rest of the groove"),
            tap("t1", "Backbeat on your own", "The snare drops out. You keep 2 and 4.", "backbeat", 100, guide: 8, solo: 12, lane: false, skill: .steady),
            tap("t2", "Offbeats on your own", "The guitar drops out. You keep the &s.", "offbeats", 96, guide: 8, solo: 12, lane: false, skill: .syncopation),
        ]),
        lesson("u3l5", "Call & response", "Hear a rhythm, play it back.", "arrow.triangle.2.circlepath", [
            card("echo", "Call and response", "Call and response is how rhythm is taught all over the world, from West African drum circles to Indian tabla lessons: the teacher plays, you play it back. Listen to one bar, then answer in the next."),
            quiz("q1", "In call and response, you…", ["Play along at the same time", "Listen, then play it back", "Make up something new"], 1, tip: "echo", key: "the teacher plays, you play it back"),
            tap("t1", "Echo the backbeat", "Listen for one bar, then tap it back.", "backbeat", 90, guide: 24, echo: true, skill: .steady),
            tap("t2", "Echo something new", "A rhythm from Cuba. You'll meet it properly next unit.", "tresillo", 80, guide: 24, echo: true, skill: .syncopation),
        ]),
        lesson("u3c", "Checkpoint: Steady", "Prove your inner clock.", "trophy.fill", checkpoint: true, [
            tap("t1", "Long silence", "Keep the beat through a long gap.", "pulse", 100, guide: 6, solo: 16, mode: .silent, lane: false, skill: .steady),
            tap("t2", "Eighths alone", "Keep the eighths over the click.", "eighths", 90, guide: 8, solo: 10, mode: .clickOnly, lane: false, skill: .subdivision),
            quiz("q1", "Slowing down without meaning to is called…", ["Rushing", "Dragging", "Swinging"], 1, tip: nil, key: nil),
            tap("t3", "Backbeat alone", "Hold 2 and 4 when the snare drops.", "backbeat", 108, guide: 8, solo: 10, lane: false, skill: .steady),
            tap("t4", "Echo", "Answer the offbeats.", "offbeats", 96, guide: 20, echo: true, skill: .syncopation),
        ]),
    ])

    static let unit4 = LessonUnit(id: 4, title: "Caribbean Grooves", subtitle: "Clave, reggae and the roots of reggaeton", symbol: "sun.max.fill", lessons: [
        rhythmLesson("u4l1", "tresillo", goal: "The 3 + 3 + 2 that's everywhere.",
                     quiz: ("How does tresillo split eight pulses?", ["4 + 4", "3 + 3 + 2", "2 + 2 + 2 + 2"], 1, "3 + 3 + 2"),
                     slow: 70, normal: 90, skill: .syncopation, extra: [
                        rhythmCard("hab", "habanera"),
                        tap("hab-t", "Habanera", "Tresillo plus one: tap the habanera bass.", "habanera", 76, skill: .syncopation),
                     ]),
        rhythmLesson("u4l2", "son32", title: "Son clave", goal: "Play the key of Cuban music.",
                     quiz: ("How many strokes does the clave have?", ["Three", "Five", "Eight"], 1, "five strokes"),
                     slow: 72, normal: 92, skill: .syncopation),
        lesson("u4l3", "2-3 and rumba", "Flip the clave, then delay it.", "sun.max.fill", [
            rhythmCard("c23", "son23"),
            rhythmCard("rum", "rumba"),
            quiz("q1", "What does rumba clave change?", ["It moves the third stroke later", "It adds a sixth stroke", "It's twice as fast"], 0, tip: "rum", key: "moves the third stroke"),
            tap("t1", "2-3 son clave", "Two side first.", "son23", 82, skill: .syncopation),
            tap("t2", "Rumba clave", "Feel the late third stroke.", "rumba", 90, guide: 12, solo: 8, skill: .syncopation),
        ]),
        rhythmLesson("u4l4", "onedrop", goal: "Reggae's laid-back skank and drop.",
                     quiz: ("In the one drop, kick and rim land together on…", ["Beat 1", "Beat 3", "Every beat"], 1, "on beat 3"),
                     slow: 66, normal: 76, skill: .syncopation, extra: [
                        quiz("q2", "What is a riddim?", ["A song's instrumental backing", "A kind of drum", "A dance step"], 0, tip: "count", key: "riddim"),
                        tap("drop", "Tap the drop", "Now tap only the drop on beat 3.", "onedrop", 76, tap: .tracks([1]), guide: 18, skill: .steady),
                     ]),
        rhythmLesson("u4l5", "dembow", goal: "The beat under every reggaeton hit.",
                     quiz: ("Dembow is the beat of…", ["Reggaeton", "Flamenco", "Bossa nova"], 0, "reggaeton"),
                     slow: 80, normal: 92, skill: .syncopation),
        lesson("u4c", "Checkpoint: Caribbean", "Clave, reggae and dembow without the dots.", "trophy.fill", checkpoint: true, [
            tap("t1", "Son clave", "3-2, from memory.", "son32", 100, guide: 11, solo: 8, lane: false, skill: .syncopation),
            tap("t2", "Rumba clave", "Late third stroke.", "rumba", 100, guide: 11, solo: 8, lane: false, skill: .syncopation),
            quiz("q1", "In 3-2 son clave, which side comes first?", ["The side with three strokes", "The side with two strokes"], 0, tip: nil, key: nil),
            tap("t3", "One drop", "Skank on 2 and 4.", "onedrop", 80, guide: 12, solo: 10, lane: false, skill: .syncopation),
            tap("t4", "Dembow", "Boom-ch-boom-chick.", "dembow", 96, guide: 10, solo: 8, lane: false, skill: .syncopation),
            tap("t5", "Echo tresillo", "Hear it, play it back.", "tresillo", 100, guide: 20, echo: true, skill: .syncopation),
        ]),
    ])

    static let unit5 = LessonUnit(id: 5, title: "Africa: The Source", subtitle: "Bells, djembes and three against two", symbol: "circle.hexagongrid.fill", lessons: [
        rhythmLesson("u5l1", "bell12", goal: "The timeline that runs West African music.",
                     quiz: ("How many strokes does the 12/8 bell pattern have?", ["Five", "Seven", "Twelve"], 1, "seven-stroke"),
                     slow: 60, normal: 80, skill: .polyrhythm),
        rhythmLesson("u5l2", "hemiola", goal: "Three and two at the same time.",
                     quiz: ("Where do the three and the two meet?", ["Only on 1", "On every beat", "Never"], 0, "only meet on 1"),
                     slow: 50, normal: 66, skill: .polyrhythm, extra: [
                        tap("two", "Now the two", "Switch hands: tap the low two while the three keeps going.", "hemiola", 60, tap: .tracks([1]), skill: .polyrhythm),
                     ]),
        rhythmLesson("u5l3", "kpanlogo", goal: "Ghana's bell, Cuba's clave.",
                     quiz: ("Kpanlogo's bell plays the same pattern as…", ["Cuba's son clave", "India's teentaal", "A waltz"], 0, "son clave"),
                     slow: 90, normal: 110, skill: .syncopation),
        rhythmLesson("u5l4", "kuku", title: "Djembe: Kuku", goal: "Bass, rest, tone, tone.",
                     quiz: ("What does the djembe accompaniment repeat?", ["Bass, rest, tone, tone", "Slap, slap, slap, slap", "Tone, bass, bass, tone"], 0, "bass, rest, tone, tone"),
                     slow: 80, normal: 100, skill: .subdivision),
        rhythmLesson("u5l5", "afrobeat", goal: "Fela and Tony Allen's offbeat engine.",
                     quiz: ("Who created Afrobeat with Fela Kuti?", ["Tony Allen", "Carlton Barrett", "João Gilberto"], 0, "Tony Allen"),
                     slow: 90, normal: 106, skill: .syncopation),
        lesson("u5c", "Checkpoint: Africa", "Bells, polyrhythm and offbeats.", "trophy.fill", checkpoint: true, [
            tap("t1", "12/8 bell", "Seven strokes, from memory.", "bell12", 88, guide: 11, solo: 9, lane: false, skill: .polyrhythm),
            tap("t2", "Three over two", "Keep the three when it drops out.", "hemiola", 72, guide: 10, solo: 8, lane: false, skill: .polyrhythm),
            quiz("q1", "Kpanlogo comes from…", ["Ghana", "Guinea", "Nigeria"], 0, tip: nil, key: nil),
            tap("t3", "Kpanlogo", "The bell.", "kpanlogo", 112, guide: 10, solo: 8, lane: false, skill: .syncopation),
            tap("t4", "Kuku", "Tone, tone.", "kuku", 104, guide: 10, solo: 8, lane: false, skill: .subdivision),
            tap("t5", "Afrobeat", "Every &.", "afrobeat", 108, guide: 10, solo: 8, lane: false, skill: .syncopation),
        ]),
    ])

    static let unit6 = LessonUnit(id: 6, title: "Middle East & Persia", subtitle: "Dum, tek and limping rhythms", symbol: "moon.stars.fill", lessons: [
        rhythmLesson("u6l1", "maqsum", title: "Dum & tek: Maqsum", goal: "The most common Arabic rhythm.",
                     quiz: ("On a darbuka, 'dum' is…", ["The deep sound from the centre", "The bright edge", "A silent beat"], 0, "the deep centre"),
                     slow: 80, normal: 100, skill: .syncopation),
        lesson("u6l2", "Baladi & Saidi", "Two cousins of maqsum.", "moon.stars.fill", [
            rhythmCard("bal", "baladi"),
            rhythmCard("sai", "saidi"),
            quiz("q1", "How is baladi different from maqsum?", ["A doubled dum at the start", "It's in 7/8", "It has no teks"], 0, tip: "bal", key: "doubled dum"),
            tap("t1", "Baladi", "Dum Dum . Tek Dum . Tek .", "baladi", 88, skill: .syncopation),
            tap("t2", "Saidi", "Dum Tek . Dum Dum . Tek .", "saidi", 100, guide: 12, solo: 8, skill: .syncopation),
        ]),
        rhythmLesson("u6l3", "malfuf", goal: "Fast and wrapped.",
                     quiz: ("Malfuf has the same shape as…", ["Cuban tresillo", "Jazz swing", "A waltz"], 0, "tresillo"),
                     slow: 80, normal: 108, skill: .syncopation),
        rhythmLesson("u6l4", "persian68", title: "Persian 6/8", goal: "Shesh-o-hasht, the roll of Persian dance.",
                     quiz: ("Shesh-o-hasht means…", ["Six-eight", "Seven-eight", "Fast dance"], 0, "six-eight"),
                     slow: 70, normal: 90, skill: .subdivision),
        rhythmLesson("u6l5", "karsilama", title: "Aksak: 9/8", goal: "Three short beats and one long one.",
                     quiz: ("How do karşılama's nine pulses group?", ["2 + 2 + 2 + 3", "3 + 3 + 3", "4 + 5"], 0, "2 + 2 + 2 + 3"),
                     slow: 90, normal: 120, skill: .oddMeter, extra: [
                        quiz("q2", "What does 'aksak' mean?", ["Limping", "Fast", "Sacred"], 0, tip: "about", key: "limping"),
                     ]),
        lesson("u6c", "Checkpoint: Middle East", "Dum, tek and nine.", "trophy.fill", checkpoint: true, [
            tap("t1", "Maqsum", "Dum Tek . Tek Dum . Tek .", "maqsum", 108, guide: 10, solo: 8, lane: false, skill: .syncopation),
            tap("t2", "Saidi", "Dum Tek . Dum Dum . Tek .", "saidi", 104, guide: 10, solo: 8, lane: false, skill: .syncopation),
            quiz("q1", "In 'aksak' rhythms, the beats are…", ["Uneven, long and short", "Always the same length", "Silent"], 0, tip: nil, key: nil),
            tap("t3", "Malfuf", "Fast 3 + 3 + 2.", "malfuf", 116, guide: 10, solo: 8, lane: false, skill: .syncopation),
            tap("t4", "Persian 6/8", "Dum . Tak Dum Tak .", "persian68", 96, guide: 10, solo: 8, lane: false, skill: .subdivision),
            tap("t5", "Karşılama", "2 + 2 + 2 + 3.", "karsilama", 128, guide: 10, solo: 8, lane: false, skill: .oddMeter),
        ]),
    ])

    static let unit7 = LessonUnit(id: 7, title: "India & East Asia", subtitle: "Talas, taiko and dong dong qiang", symbol: "hands.clap.fill", lessons: [
        rhythmLesson("u7l1", "teentaal", title: "Clap & wave: Teentaal", goal: "Keep a 16-beat cycle with your hands.",
                     quiz: ("In teentaal, what happens on beat 9?", ["A silent wave", "The loudest clap", "It's skipped"], 0, "a silent wave on 9"),
                     slow: 64, normal: 84, skill: .steady, extra: [
                        quiz("q2", "Where does everyone land together?", ["On sam, beat 1", "On beat 9", "On the last beat"], 0, tip: "count", key: "sam"),
                     ]),
        lesson("u7l2", "Keherwa & Dadra", "Eight beats and six.", "hands.clap.fill", [
            rhythmCard("keh", "keherwa"),
            rhythmCard("dad", "dadra"),
            quiz("q1", "How many beats does keherwa have?", ["6", "8", "16"], 1, tip: "keh", key: "8-beat"),
            tap("t1", "Keherwa", "Tap the bayan: Dha Ge … Ka Dhi.", "keherwa", 100, skill: .syncopation),
            tap("t2", "Dadra", "Tap the bayan: Dha Dhi . Dha.", "dadra", 110, guide: 12, solo: 8, skill: .subdivision),
        ]),
        rhythmLesson("u7l3", "rupak", title: "Rupak: start on a wave", goal: "Seven beats that begin empty.",
                     quiz: ("What's special about Rupak's beat 1?", ["It falls on a wave, not a clap", "It's twice as long", "Only the bayan plays it"], 0, "falls on a wave"),
                     slow: 80, normal: 100, skill: .oddMeter),
        rhythmLesson("u7l4", "taiko", title: "Taiko: Don doko", goal: "Speak it, then play it.",
                     quiz: ("In kuchi shōga, 'ka' means…", ["A hit on the rim", "A big centre hit", "Two quick hits"], 0, "'ka' for the rim"),
                     slow: 80, normal: 100, skill: .syncopation, extra: [
                        tap("jiuchi", "Jiuchi", "Now the small drum's base rhythm: don doko, don doko.", "taiko", 88, tap: .tracks([2]), skill: .subdivision),
                     ]),
        rhythmLesson("u7l5", "dongqiang", goal: "The sound of Chinese New Year.",
                     quiz: ("'Qiang' is the sound of…", ["Gong and cymbals", "The big drum", "A flute"], 0, "'qiang' for the clash of gong and cymbals"),
                     slow: 80, normal: 100, skill: .syncopation),
        lesson("u7c", "Checkpoint: Asia", "Talas and drums from India, Japan and China.", "trophy.fill", checkpoint: true, [
            tap("t1", "Teentaal", "Clap 1, 5 and 13. Wave on 9.", "teentaal", 92, guide: 12, solo: 12, lane: false, skill: .steady),
            tap("t2", "Keherwa", "The bayan line.", "keherwa", 116, guide: 10, solo: 8, lane: false, skill: .syncopation),
            quiz("q1", "Rupak has how many beats?", ["7", "8", "16"], 0, tip: nil, key: nil),
            tap("t3", "Rupak", "Claps on 4 and 6.", "rupak", 108, guide: 10, solo: 8, lane: false, skill: .oddMeter),
            tap("t4", "Taiko", "Don . Don Don . Ka Ka.", "taiko", 108, guide: 10, solo: 8, lane: false, skill: .syncopation),
            tap("t5", "Dong dong qiang", "Drum and cymbals.", "dongqiang", 108, guide: 10, solo: 8, lane: false, skill: .syncopation),
        ]),
    ])

    static let unit8 = LessonUnit(id: 8, title: "Europe & the Americas", subtitle: "Flamenco, Balkan meters, Brazil and Colombia", symbol: "globe.americas.fill", lessons: [
        rhythmLesson("u8l1", "solea", title: "Flamenco compás", goal: "The wheel of twelve.",
                     quiz: ("Where are soleá's accents?", ["3, 6, 8, 10 and 12", "1, 5 and 9", "Every beat"], 0, "accents on 3, 6, 8, 10 and 12"),
                     slow: 90, normal: 120, skill: .oddMeter),
        lesson("u8l2", "Balkan 7 & 11", "Quick, quick, slow.", "music.note.house.fill", [
            rhythmCard("rach", "rachenitsa"),
            rhythmCard("kop", "kopanitsa"),
            quiz("q1", "How does rachenitsa group its seven pulses?", ["2 + 2 + 3", "3 + 4", "1 + 6"], 0, tip: "rach", key: "2 + 2 + 3"),
            tap("t1", "Rachenitsa", "Tap each group start: 1-2 1-2 1-2-3.", "rachenitsa", 110, skill: .oddMeter),
            tap("t2", "Kopanitsa", "Eleven: 2 2 3 2 2.", "kopanitsa", 120, guide: 12, solo: 8, skill: .oddMeter),
        ]),
        rhythmLesson("u8l3", "cumbia", goal: "Colombia's coastal heartbeat.",
                     quiz: ("Where was cumbia born?", ["Colombia's Caribbean coast", "Rio de Janeiro", "Havana"], 0, "Colombia's Caribbean coast"),
                     slow: 80, normal: 92, skill: .syncopation, extra: [
                        tap("guach", "Guacharaca", "Now the scraper: chi-ki-chi on every beat.", "cumbia", 84, tap: .tracks([1]), skill: .subdivision),
                     ]),
        lesson("u8l4", "Bossa & samba", "Two faces of Brazil.", "leaf.fill", [
            rhythmCard("bos", "bossa"),
            rhythmCard("sam", "samba"),
            quiz("q1", "Samba's big surdo drum hits hard on…", ["Beat 2", "Beat 1", "Every sixteenth"], 0, tip: "sam", key: "hits hard on 2"),
            tap("t1", "Bossa nova", "Tap the rim click.", "bossa", 110, skill: .syncopation),
            tap("t2", "Samba", "Tap the surdo, soft 1 and hard 2.", "samba", 100, guide: 12, solo: 8, skill: .pulse),
        ]),
        lesson("u8l5", "Baião & joropo", "Northeast Brazil and the Llanos.", "leaf.fill", [
            rhythmCard("bai", "baiao"),
            rhythmCard("jor", "joropo"),
            quiz("q1", "Joropo comes from…", ["The Llanos of Colombia and Venezuela", "Northeast Brazil", "Andalusia"], 0, tip: "jor", key: "the Llanos"),
            tap("t1", "Baião", "Dum . . dum, rest.", "baiao", 90, skill: .syncopation),
            tap("t2", "Joropo", "Tap the bass: it feels in 2 while the claps feel in 3.", "joropo", 140, guide: 12, solo: 8, skill: .polyrhythm),
        ]),
        lesson("u8c", "Final checkpoint: World tour", "One lap around the planet.", "trophy.fill", checkpoint: true, [
            tap("t1", "Soleá", "Accents on 3, 6, 8, 10, 12.", "solea", 128, guide: 10, solo: 8, lane: false, skill: .oddMeter),
            tap("t2", "Rachenitsa", "2 + 2 + 3.", "rachenitsa", 140, guide: 10, solo: 8, lane: false, skill: .oddMeter),
            tap("t3", "Cumbia", "The llamador.", "cumbia", 96, guide: 10, solo: 8, lane: false, skill: .syncopation),
            quiz("q1", "Which of these is NOT in 4/4 or 2/4?", ["Rachenitsa", "Dembow", "Son clave"], 0, tip: nil, key: nil),
            tap("t4", "Samba", "The surdo.", "samba", 104, guide: 10, solo: 8, lane: false, skill: .pulse),
            tap("t5", "Teentaal", "Claps and the silent wave.", "teentaal", 100, guide: 12, solo: 12, lane: false, skill: .steady),
            tap("t6", "12/8 bell", "Back to the source.", "bell12", 96, guide: 10, solo: 8, lane: false, skill: .polyrhythm),
        ]),
    ])
}
