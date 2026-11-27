// swift-tools-version: 6.0
import PackageDescription

// Pure, UI-free logic: the world-rhythm library, drum synthesis, exercise timelines, timing scores,
// curriculum, ranks and the generative music. Unit-tested on macOS with `swift test` (no simulator needed).
let package = Package(
    name: "RiddimCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "RiddimCore", targets: ["RiddimCore"])],
    targets: [
        // Always optimised, even in Debug: drums and music are synthesised in real time on the audio thread.
        .target(name: "RiddimCore", swiftSettings: [.swiftLanguageMode(.v5), .unsafeFlags(["-O"])]),
        .testTarget(name: "RiddimCoreTests", dependencies: ["RiddimCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
