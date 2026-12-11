import Foundation

/// 0.20: what the start-up check looks at. Anything missing puts an orange dot on the menu-bar mark,
/// and the menu says what it is — so it is found at once, not in the middle of a dictation.
public enum StartCheck {
    public struct Findings: Equatable, Sendable {
        public var microphoneAllowed: Bool
        public var microphoneFound: Bool
        public var keysWatched: Bool
        public var typingAllowed: Bool
        /// The chosen languages that cannot listen on this device yet (still downloading counts as fine).
        public var languagesMissing: [String]
        public init(microphoneAllowed: Bool, microphoneFound: Bool, keysWatched: Bool, typingAllowed: Bool,
                    languagesMissing: [String]) {
            self.microphoneAllowed = microphoneAllowed
            self.microphoneFound = microphoneFound
            self.keysWatched = keysWatched
            self.typingAllowed = typingAllowed
            self.languagesMissing = languagesMissing
        }
    }

    /// One plain line per missing thing, most important first. Empty = all fine, no dot.
    public static func problems(_ f: Findings) -> [String] {
        var lines: [String] = []
        if !f.microphoneAllowed { lines.append("The microphone is not allowed") }
        else if !f.microphoneFound { lines.append("No microphone found") }
        if !f.keysWatched { lines.append("The hold key is not allowed (Input Monitoring)") }
        if !f.typingAllowed { lines.append("Typing into other apps is not allowed (Accessibility)") }
        for name in f.languagesMissing {
            lines.append(name == "No language" ? "No language is ready on this Mac yet" : "\(name) is not on this Mac yet")
        }
        return lines
    }
}

/// 0.20: time limits so a dictation can never hang.
public enum StuckLimit {
    /// Listening stops by itself after this many seconds, also when locked on.
    public static let listening: Double = 300
    /// How long "Writing…" may take for a recording of `seconds`: 15 s plus a quarter of its length.
    public static func writing(seconds: Double) -> Double { 15 + max(0, seconds) / 4 }
}
