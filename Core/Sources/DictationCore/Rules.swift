import Foundation

/// Tidying by rule: what the app does to the heard words without any writing help.
/// It is careful on purpose: it only takes out what is certainly not meant as text.
public enum Rules {

    // MARK: Spoken commands

    public enum Command: CaseIterable, Sendable {
        case newLine, newParagraph, scratchThat
        /// How the command is said in each language.
        public func said(in language: Language) -> String {
            switch (self, language) {
            case (.newLine, .en): return "new line"
            case (.newLine, .sv): return "ny rad"
            case (.newLine, .de): return "neue Zeile"
            case (.newParagraph, .en): return "new paragraph"
            case (.newParagraph, .sv): return "nytt stycke"
            case (.newParagraph, .de): return "neuer Absatz"
            case (.scratchThat, .en): return "scratch that"
            case (.scratchThat, .sv): return "stryk det"
            case (.scratchThat, .de): return "streich das"
            }
        }
        /// A command is heard in every language, whatever language the rest was in.
        var allSaid: [String] { Language.allCases.map { said(in: $0) } }
    }

    /// Sounds that are not words. Per language, because "er" is a filler in English and "he" in German.
    static func fillers(_ language: Language) -> [String] {
        switch language {
        case .en: return ["um", "uh", "uhm", "umm", "er", "erm", "hmm", "mhm"]
        case .sv: return ["öh", "öhm", "eh", "ehm", "äh", "hmm", "mm"]
        case .de: return ["äh", "ähm", "öh", "öhm", "hm", "hmm", "mhm"]
        }
    }

    // MARK: The whole pass

    /// Everything by rule, in order: scratch that, fillers, my words, new line and new paragraph, tidy spaces, capitals.
    /// Short phrases are NOT put in here: `expand` does that last, so the writing help never rewrites them.
    public static func tidy(_ raw: String, language: Language, words: [Word] = [], removeFillers: Bool = true) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        text = scratch(text)
        if removeFillers { text = withoutFillers(text, language: language) }
        text = spell(text, words: words)
        text = lineBreaks(text)
        text = neat(text)
        return text
    }

    // MARK: Steps

    /// "scratch that" takes away the sentence said just before it (back to the last full stop or line break).
    public static func scratch(_ text: String) -> String {
        var out = text
        let pattern = "(?i)[,.!?]?\\s*(?<![\\p{L}])(" + Command.scratchThat.allSaid.map(NSRegularExpression.escapedPattern).joined(separator: "|") + ")(?![\\p{L}])[.,!?]?\\s*"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return out }
        while let match = regex.firstMatch(in: out, range: NSRange(out.startIndex..., in: out)), let range = Range(match.range, in: out) {
            let before = String(out[..<range.lowerBound])
            let after = String(out[range.upperBound...])
            // Keep everything up to and including the last sentence end before the scratched sentence.
            var kept = ""
            if let cut = before.lastIndex(where: { ".!?\n".contains($0) }) {
                kept = String(before[...cut])
            }
            let joiner = kept.isEmpty || after.isEmpty || kept.hasSuffix("\n") ? "" : " "
            out = kept + joiner + after
        }
        return out
    }

    public static func withoutFillers(_ text: String, language: Language) -> String {
        let alternatives = fillers(language).map(NSRegularExpression.escapedPattern).joined(separator: "|")
        // The filler, a comma or dots right after it, and the space that follows.
        let pattern = "(?i)(?<![\\p{L}\\p{N}])(" + alternatives + ")(?![\\p{L}\\p{N}])(,|\\.\\.\\.|…)?\\s*"
        return text.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
    }

    /// "My words": the listed spelling replaces the same word in any capitals, and every "heard as" spelling.
    public static func spell(_ text: String, words: [Word]) -> String {
        var out = text
        // Longest first, so "New York Times" wins over "New York".
        var pairs: [(from: String, to: String)] = []
        for word in words where !word.removed {
            let to = word.text.trimmingCharacters(in: .whitespaces)
            guard !to.isEmpty else { continue }
            pairs.append((to, to))
            for heard in word.heardAs {
                let from = heard.trimmingCharacters(in: .whitespaces)
                if !from.isEmpty { pairs.append((from, to)) }
            }
        }
        for pair in pairs.sorted(by: { $0.from.count > $1.from.count }) {
            out = replaceWhole(pair.from, with: pair.to, in: out)
        }
        return out
    }

    /// 0.18: which words this text gets fixed by — a word counts once when one of its "heard as" spellings
    /// is in the text (the right spelling itself is not counted: nothing was wrong).
    public static func fixes(in text: String, words: [Word]) -> Set<UUID> {
        var hit: Set<UUID> = []
        for word in words where !word.removed {
            let right = word.text.trimmingCharacters(in: .whitespaces).lowercased()
            for heard in word.heardAs {
                let from = heard.trimmingCharacters(in: .whitespaces)
                guard !from.isEmpty, from.lowercased() != right else { continue }
                if containsWhole(from, in: text) { hit.insert(word.id); break }
            }
        }
        return hit
    }

    static func containsWhole(_ part: String, in text: String) -> Bool {
        let pattern = "(?i)(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: part) + "(?![\\p{L}\\p{N}])"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    /// "Short phrases": the short name becomes the long text.
    public static func expand(_ text: String, phrases: [Phrase]) -> String {
        var out = text
        for phrase in phrases.filter({ !$0.removed }).sorted(by: { $0.name.count > $1.name.count }) {
            let name = phrase.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            out = replaceWhole(name, with: phrase.text, in: out)
        }
        return out
    }

    /// True when the text is nothing but one short phrase's name (then no writing help is needed).
    public static func isOnlyPhrase(_ text: String, phrases: [Phrase]) -> Bool {
        let bare = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters)).lowercased()
        return phrases.contains { !$0.removed && $0.name.trimmingCharacters(in: .whitespaces).lowercased() == bare && !bare.isEmpty }
    }

    /// "new line" and "new paragraph" become real line breaks.
    public static func lineBreaks(_ text: String) -> String {
        var out = text
        for (command, breakText) in [(Command.newParagraph, "\n\n"), (Command.newLine, "\n")] {
            let alternatives = command.allSaid.map(NSRegularExpression.escapedPattern).joined(separator: "|")
            let pattern = "(?i)[ \\t]*,?[ \\t]*(?<![\\p{L}])(" + alternatives + ")(?![\\p{L}])[.,!?]?[ \\t]*"
            out = out.replacingOccurrences(of: pattern, with: breakText, options: .regularExpression)
        }
        return out
    }

    /// Spaces and capitals: no double spaces, no space before a comma, a capital at each sentence start.
    public static func neat(_ text: String) -> String {
        var out = text
        out = out.replacingOccurrences(of: "[ \\t]{2,}", with: " ", options: .regularExpression)
        out = out.replacingOccurrences(of: "[ \\t]+([,.!?;:])", with: "$1", options: .regularExpression)
        out = out.replacingOccurrences(of: "[ \\t]+\\n", with: "\n", options: .regularExpression)
        out = out.replacingOccurrences(of: "\\n[ \\t]+", with: "\n", options: .regularExpression)
        out = out.replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
        out = out.replacingOccurrences(of: "^[,;:]\\s*", with: "", options: .regularExpression)
        out = out.trimmingCharacters(in: .whitespacesAndNewlines)
        return capitalised(out)
    }

    static func capitalised(_ text: String) -> String {
        var out = ""
        var atStart = true
        for character in text {
            if atStart, character.isLetter {
                out += String(character).uppercased()
                atStart = false
            } else {
                out.append(character)
                if ".!?\n".contains(character) { atStart = true }
                else if !character.isWhitespace, !"\"“”'‘’(-•".contains(character) { atStart = false }
            }
        }
        return out
    }

    /// Replaces `from` where it stands as a whole word or group of words, in any capitals.
    static func replaceWhole(_ from: String, with to: String, in text: String) -> String {
        let pattern = "(?i)(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: from) + "(?![\\p{L}\\p{N}])"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        return regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text),
                                              withTemplate: NSRegularExpression.escapedTemplate(for: to))
    }
}
