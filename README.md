# 🥁 Riddim: keep your rhythm

**▶ [See it in action](https://slicingreaper.github.io/riddim/)**: screenshots and a tour. Run it yourself with Xcode (below).

![iOS 18+](https://img.shields.io/badge/iOS-18%2B-2F80FF?style=flat-square&logo=apple&logoColor=white&labelColor=000000) ![SwiftUI](https://img.shields.io/badge/SwiftUI-native-2F80FF?style=flat-square&logo=swift&logoColor=white&labelColor=000000) ![Vibecoded](https://img.shields.io/badge/vibecoded-with%20Claude-ff5ad9?style=flat-square&labelColor=000000)

> 🤖 **Vibecoded.** This app was built by AI ([Claude](https://claude.ai)) from my prompts. I decided what to build and how it behaves, and I test it on my own iPhone, but I didn't type most of the code. Treat it as a well-used prototype, not production software.

A native iPhone app that teaches you to keep time like a drummer. You tap a big pad along with rhythms from all over the world, Riddim measures every tap to the millisecond, then the music drops out and you have to keep it going on your own.

<p align="center">
  <img src="docs/screenshots/exercise.png" width="230" alt="Tap exercise">
  <img src="docs/screenshots/learn.png" width="230" alt="Lesson path">
  <img src="docs/screenshots/rhythm.png" width="230" alt="Son clave rhythm necklace">
</p>
<p align="center">
  <img src="docs/screenshots/grooves.png" width="230" alt="Rhythm library">
  <img src="docs/screenshots/me.png" width="230" alt="Timing stats">
  <img src="docs/screenshots/metronome.png" width="230" alt="Metronome and gap trainer">
</p>

## What it does

| | Feature | Details |
|:-:|:--|:--|
| 🛤️ | **Lesson path** | 8 units, 48 lessons. Two gentle starter units (pulse, counting, eighths, offbeats, swing), then *Keep It Steady*, then a world tour: Caribbean, Africa, Middle East & Persia, India & East Asia, Europe & the Americas. Read → quiz → tap, never a question before a card has taught the answer (unit-tested). |
| 👆 | **Tap exercises** | Count-in, dots slide into a hit line, live *Perfect / Good / Early / Late* feedback. Modes: tap along, keep it going in silence, keep your part when it drops out of the mix, and call & response. |
| ⏱️ | **Inner clock** | After each solo Riddim tells you if you rushed or dragged, and by how much. |
| 🌍 | **41 rhythms, 20 countries** | Son & rumba clave, tresillo, habanera, one drop, dembow, cumbia, joropo, bossa, samba, baião, 12/8 bell, three-over-two, kpanlogo, kuku, afrobeat, maqsum, baladi, saidi, malfuf, Persian 6/8, karşılama 9/8, teentaal, keherwa, dadra, rupak, taiko *don doko*, Chinese *dong dong qiang*, waltz, jig, soleá, rachenitsa 7/8, kopanitsa 11/8, tarantella, backbeat, swing. |
| ⭕ | **Rhythm necklaces** | Every rhythm drawn as a circle of beads with a sweeping hand, so a 7-beat tala and a 12/8 bell read the same way. Change tempo, mute parts, tap along for XP. |
| 🎚️ | **Metronome & gap trainer** | Tap tempo, 2–12 beats, subdivisions, and bars of silence to test yourself. |
| 🎯 | **Calibration** | Tap 16 clicks once; the median offset corrects for your phone and headphones (Bluetooth adds a lot). |
| 🏆 | **Game loop** | XP, 8 ranks × 3 divisions (Toe Tapper → Riddim Legend) that recolour the app, streaks, weak-spot practice, no lives or paywalls. |
| 🔊 | **Everything synthesised** | All 35 percussion sounds, the UI sounds and the dub-flavoured background music are generated in code. No samples, nothing to license. |

## How it's built

- Swift + SwiftUI (iOS 18+), SwiftData, XcodeGen, no third-party packages, no backend.
- `Packages/RiddimCore`: pure logic, unit-tested with `swift test` (27 tests): rhythm library, drum synth, exercise timelines, timing scorer, curriculum, ranks, the real-time sequencer and the generative music. Compiled with `-O` even in Debug because it runs on the audio thread.
- Timing: the sequencer is sample-accurate; each render callback records which frame plays at which host time, and touches (with their hardware timestamps) are mapped onto the same clock minus output latency and your calibration.

## Run it

See [docs/RUN_ON_IPHONE.md](docs/RUN_ON_IPHONE.md). Simulator: `scripts/sim.sh -demoData`.

## Status

v0.1.0, first build. Rhythms are common teaching versions; ones that vary a lot between players are marked as simplified in the app.
