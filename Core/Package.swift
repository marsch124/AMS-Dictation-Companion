// swift-tools-version: 5.9
// The rules of AMS Dictation Companion: what is kept, how two copies of the file become one, how spoken
// text is tidied by rule, which style an app gets, how the hold key behaves, which language was spoken.
// No screens and no microphone here, so `swift test --package-path Core` runs anywhere in seconds.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented words.
import PackageDescription

let package = Package(
    name: "DictationCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "DictationCore", targets: ["DictationCore"])],
    targets: [
        .target(name: "DictationCore"),
        .testTarget(name: "DictationCoreTests", dependencies: ["DictationCore"]),
    ]
)
