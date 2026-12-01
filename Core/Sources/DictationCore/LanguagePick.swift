import Foundation
import NaturalLanguage

/// "Automatic" language: the app listens to the same sound once per language and keeps the best result.
/// Measured on a Mac (30 Nov 2026): the listener set to the right language is about 0.9 sure of what it
/// heard; a listener set to a wrong language is under 0.5 sure and writes nonsense.
public enum LanguagePick {

    public struct Candidate: Sendable, Equatable {
        public var language: Language
        public var text: String
        /// How sure the listener was, 0…1.
        public var confidence: Double
        public init(language: Language, text: String, confidence: Double) {
            self.language = language; self.text = text; self.confidence = confidence
        }
    }

    /// Below this, with several languages to choose from, nothing was understood well enough to write down
    /// (for example German was spoken but German is not ready on the device). Measured: wrong-language listeners
    /// are at most 0.49 sure, and plain hiss was once heard as "you" with 0.63 — so 0.7, not 0.6 (0.1.3).
    public static let leastSure = 0.7

    /// How sure Apple's language recogniser is that `text` is written in `language` (0…1).
    public static func fit(_ text: String, language: Language) -> Double {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        let recogniser = NLLanguageRecognizer()
        recogniser.languageConstraints = [.english, .swedish, .german]
        recogniser.processString(trimmed)
        let hypotheses = recogniser.languageHypotheses(withMaximum: 3)
        let key: NLLanguage
        switch language { case .en: key = .english; case .sv: key = .swedish; case .de: key = .german }
        return hypotheses[key] ?? 0
    }

    /// One number per candidate: mostly how sure the listener was, a little how well the text reads as its
    /// language, and a small head start for the language of the dictation before.
    public static func score(_ candidate: Candidate, last: Language?) -> Double {
        // One or two words ("Okay", "Ja") cannot be told apart by reading them: then only the listener counts.
        let words = candidate.text.split(whereSeparator: { $0.isWhitespace }).count
        let reads = words < 3 ? 0.5 : fit(candidate.text, language: candidate.language)
        return candidate.confidence * (0.7 + 0.3 * reads) + (candidate.language == last ? 0.03 : 0)
    }

    /// The best candidate, or nil when nothing was said or (with several to choose from) nothing was understood.
    public static func pick(_ candidates: [Candidate], last: Language? = nil) -> Candidate? {
        let spoken = candidates.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !spoken.isEmpty else { return nil }
        if candidates.count == 1 { return spoken[0] }
        let best = spoken.max { a, b in
            let (sa, sb) = (score(a, last: last), score(b, last: last))
            // Equal scores: a steady order, so the same sound always gives the same answer.
            return sa != sb ? sa < sb : a.language.rawValue > b.language.rawValue
        }
        guard let best, best.confidence >= leastSure else { return nil }
        return best
    }
}
