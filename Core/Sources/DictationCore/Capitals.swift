import Foundation
import NaturalLanguage

/// 0.22: a capital only at the start of a sentence (his pick, 15 Dec). Apple's listening always starts a dictation
/// with a capital; when you dictate into the middle of a sentence, the first word is put back to small letters.
public enum Capitals {
    /// Marks that end a sentence.
    static let enders: Set<Character> = [".", "!", "?", "…"]
    /// Closing marks that may stand after the end of a sentence (`."`, `!)`).
    static let closers: Set<Character> = [")", "]", "”", "’", "\"", "'", "»"]

    /// Marks that start a list item or heading.
    static let markers: Set<Character> = ["-", "–", "—", "•", "*", "#", ">", ")", "."]
    /// English words that always keep their capital (Swedish writes these small anyway).
    static let proper: Set<String> = [
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
        "january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
        "november", "december", "english", "swedish", "german", "french", "spanish", "italian", "danish",
        "norwegian", "finnish", "dutch", "european", "american", "british", "christmas", "easter", "god",
    ]

    /// True when the text before the cursor ends a sentence, is empty, or ends a line. nil = the box was not read.
    public static func atSentenceStart(_ before: String?) -> Bool {
        guard let before else { return true }
        var rest = Substring(before)
        while let last = rest.last, last == " " || last == "\t" || last == "\u{00A0}" { rest = rest.dropLast() }
        guard let last = rest.last else { return true }
        if last.isNewline { return true }
        // A list item or heading: only marks or a number since the line began ("- ", "• ", "1) ", "# ").
        let line = rest.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).last ?? rest
        if line.allSatisfy({ markers.contains($0) || $0.isNumber || $0 == " " || $0 == "\t" }) { return true }
        while let end = rest.last, closers.contains(end) { rest = rest.dropLast() }
        guard let end = rest.last else { return true }
        return enders.contains(end)
    }

    /// The text to type: the first word in small letters when the cursor is mid-sentence. Kept as it is: German
    /// (its nouns always have a capital), "I" and "I'm", words with more capitals (NASA, McKay), words from My words,
    /// and names of people, places and companies.
    public static func adjust(_ text: String, before: String?, language: Language, keep: [String] = []) -> String {
        guard language != .de, !atSentenceStart(before) else { return text }
        guard let first = text.first, first.isUppercase, first.isLetter else { return text }
        let word = String(text.prefix { $0.isLetter || $0 == "'" || $0 == "’" || $0 == "-" })
        let bare = word.split(whereSeparator: { $0 == "'" || $0 == "’" }).first.map(String.init) ?? word
        if bare == "I" { return text }
        if word.dropFirst().contains(where: \.isUppercase) { return text }
        if keep.contains(where: { $0 == word || $0 == bare }) { return text }
        if language == .en, proper.contains(bare.lowercased()) { return text }
        if isName(bare, in: text) { return text }
        return first.lowercased() + text.dropFirst()
    }

    /// Apple's on-device language tools: is the first word a person, place or company?
    static func isName(_ word: String, in text: String) -> Bool {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        let range = text.startIndex..<text.index(text.startIndex, offsetBy: word.count)
        let (tag, _) = tagger.tag(at: range.lowerBound, unit: .word, scheme: .nameType)
        return tag == .personalName || tag == .placeName || tag == .organizationName
    }
}
