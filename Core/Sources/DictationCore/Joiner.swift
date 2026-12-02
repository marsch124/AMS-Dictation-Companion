import Foundation

/// 0.5: small rules for what is typed and shown on the Mac.
public enum Joiner {
    /// A dictation into the same app within this time continues the last one.
    public static let within: TimeInterval = 60

    /// Pick 1: a space goes first when you dictate again into the same app within a minute — so two texts never
    /// run together ("…nowOkay") — unless the new text starts with a mark that hugs the word before (. , ! ? …).
    public static func needsSpace(previousApp: String?, previousAt: Date?, app: String, now: Date, text: String) -> Bool {
        guard let previousApp, let previousAt, !app.isEmpty, previousApp == app else { return false }
        let gap = now.timeIntervalSince(previousAt)
        guard gap >= 0, gap <= within, let first = text.first else { return false }
        if first.isWhitespace || first.isNewline { return false }
        return !".,;:!?)…»”'’".contains(first)
    }

    /// Pick 5: the last few words heard, for the pill while you speak ("…" in front when there were more).
    public static func tail(_ text: String, words: Int = 7) -> String {
        let all = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        guard all.count > words else { return all.joined(separator: " ") }
        return "…" + all.suffix(words).joined(separator: " ")
    }
}
