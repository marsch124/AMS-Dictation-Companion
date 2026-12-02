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

    /// 0.10: the live words as two lines for the pill — the words wrap at `width` letters, only the last two lines
    /// show: `older` (dim, may be empty) above `newest` (bright, where the new words roll in).
    public static func twoLines(_ text: String, width: Int = 30) -> (older: String, newest: String) {
        var lines: [String] = []
        var current = ""
        for word in text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }) {
            if current.isEmpty { current = String(word) }
            else if current.count + 1 + word.count <= width { current += " " + word }
            else { lines.append(current); current = String(word) }
        }
        if !current.isEmpty { lines.append(current) }
        guard let newest = lines.last else { return ("", "") }
        return (lines.count > 1 ? lines[lines.count - 2] : "", newest)
    }

    /// 0.11: the index of the first word of the newest line (`twoLines`) among all the words — a word tapped in the
    /// pill's top row opens the fix window with this index + its place in the line picked.
    public static func newestLineStart(_ text: String, width: Int = 30) -> Int {
        let all = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
        let line = twoLines(text, width: width).newest.split(separator: " ").count
        return max(all - line, 0)
    }
}
