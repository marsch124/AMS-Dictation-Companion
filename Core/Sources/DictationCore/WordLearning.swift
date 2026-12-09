import Foundation

/// "Fix last dictation" (0.3): turns one correction into a My words entry, so the same mistake is fixed from the
/// next dictation on. The screens only pick the words and call these.
public enum WordLearning {

    /// The words of a text as they are shown to click on (split at spaces).
    public static func tokens(_ text: String) -> [String] {
        text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    /// What was heard wrong: the clicked words from the first to the last (a gap is filled in, because the
    /// listening wrote neighbouring words), without the punctuation around them.
    public static func misheard(tokens: [String], selected: Set<Int>) -> String {
        let valid = selected.filter { tokens.indices.contains($0) }
        guard let first = valid.min(), let last = valid.max() else { return "" }
        return tokens[first...last].joined(separator: " ")
            .trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
    }

    /// The word to save: the existing word with this spelling gets the wrong one added to "Heard as";
    /// otherwise a new word. Nothing is added to "Heard as" when the wrong and the right spelling are the same
    /// (then the word is only made known). Returns nil when the right spelling is empty.
    public static func learn(wrong: String, right: String, words: [Word]) -> Word? {
        let right = right.trimmingCharacters(in: .whitespacesAndNewlines)
        let wrong = wrong.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !right.isEmpty else { return nil }
        let addsHeard = !wrong.isEmpty && wrong != right.lowercased()
        if var word = words.first(where: { !$0.removed && $0.text.compare(right, options: .caseInsensitive) == .orderedSame }) {
            if addsHeard, !word.heardAs.contains(where: { $0.lowercased() == wrong }) { word.heardAs.append(wrong) }
            return word
        }
        return Word(text: right, heardAs: addsHeard ? [wrong] : [])
    }

    /// 0.18: ask "Just this time / Always" before learning, when every misheard word is an everyday word
    /// (`isKnown` = the Mac's dictionary knows it). Learning "there" → "their" would change every right "there" too.
    public static func needsAsking(wrong: String, isKnown: (String) -> Bool) -> Bool {
        let parts = tokens(wrong).map { $0.trimmingCharacters(in: .punctuationCharacters) }.filter { !$0.isEmpty }
        return !parts.isEmpty && parts.allSatisfy(isKnown)
    }

    /// 0.18: the pill's word after a correction.
    public static func pillText(learned: String?) -> String {
        guard let learned, !learned.isEmpty else { return "Corrected" }
        return "Corrected — learned " + learned
    }

    /// 0.13: the text with the clicked words replaced by the right spelling (punctuation, spaces and line breaks stay).
    /// Nil when nothing valid is picked.
    public static func corrected(text: String, selected: Set<Int>, right: String) -> String? {
        var ranges: [Range<String.Index>] = []
        var start: String.Index?
        var i = text.startIndex
        while i < text.endIndex {
            if text[i].isWhitespace {
                if let st = start { ranges.append(st..<i); start = nil }
            } else if start == nil { start = i }
            i = text.index(after: i)
        }
        if let st = start { ranges.append(st..<text.endIndex) }
        let valid = selected.filter { ranges.indices.contains($0) }
        let right = right.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = valid.min(), let last = valid.max(), !right.isEmpty else { return nil }
        let part = text[ranges[first].lowerBound..<ranges[last].upperBound]
        let core = part.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        guard !core.isEmpty, let hit = part.range(of: core) else { return nil }
        return text.replacingCharacters(in: hit, with: right)
    }

    /// 0.16: the text with `extra` added right before the first picked word or right after the last picked word
    /// (the word keeps its punctuation; one space between). Nil when nothing valid is picked or `extra` is empty.
    public static func inserted(text: String, selected: Set<Int>, after: Bool, extra: String) -> String? {
        var ranges: [Range<String.Index>] = []
        var start: String.Index?
        var i = text.startIndex
        while i < text.endIndex {
            if text[i].isWhitespace {
                if let st = start { ranges.append(st..<i); start = nil }
            } else if start == nil { start = i }
            i = text.index(after: i)
        }
        if let st = start { ranges.append(st..<text.endIndex) }
        let valid = selected.filter { ranges.indices.contains($0) }
        let extra = extra.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = valid.min(), let last = valid.max(), !extra.isEmpty else { return nil }
        var result = text
        if after {
            result.insert(contentsOf: " " + extra, at: ranges[last].upperBound)
        } else {
            result.insert(contentsOf: extra + " ", at: ranges[first].lowerBound)
        }
        return result
    }
}
