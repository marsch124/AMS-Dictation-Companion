import Foundation

/// 0.24: the search field on My words; 0.25: also on Texts and Short phrases.
public enum WordSearch {
    /// The words that match what is typed: in the word itself or in one of its "Heard as" spellings.
    /// Capitals and accents do not matter ("goteborg" finds "Göteborg"); nothing typed = every word, in the same order.
    public static func matches(_ words: [Word], _ typed: String) -> [Word] {
        find(words, typed) { [$0.text] + $0.heardAs }
    }

    /// Dictated texts: in the text itself or the name of the app it went to ("Mail").
    public static func matches(_ texts: [TextEntry], _ typed: String) -> [TextEntry] {
        find(texts, typed) { [$0.text, $0.app] }
    }

    /// Short phrases: in the short name or anywhere in the long text.
    public static func matches(_ phrases: [Phrase], _ typed: String) -> [Phrase] {
        find(phrases, typed) { [$0.name, $0.text] }
    }

    private static func find<Item>(_ items: [Item], _ typed: String, in fields: (Item) -> [String]) -> [Item] {
        let query = fold(typed.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !query.isEmpty else { return items }
        return items.filter { fields($0).contains { fold($0).contains(query) } }
    }

    /// 0.26: the count beside the field: "41 words", and while something is typed "3 of 41 words". `one` is "word".
    public static func count(shown: Int, of total: Int, typed: String, one: String) -> String {
        let name = total == 1 ? one : one + "s"
        let searching = !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return searching ? "\(shown) of \(total) \(name)" : "\(total) \(name)"
    }

    static func fold(_ text: String) -> String {
        // A curly apostrophe (the iPhone types it by itself) counts as a straight one.
        text.replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(of: "\u{2018}", with: "'")
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }
}

/// 0.24 (Mac): what the Escape key does in the big window.
public enum EscapeKey {
    public enum Action: Equatable, Sendable {
        /// Not ours: the key goes on to whatever has it (a small window, a pop-up form, a half-typed accent).
        case pass
        /// A page with something in its search field: the first press empties it.
        case clearSearch
        case closeWindow
    }

    /// - bigWindow: the key was pressed in the app's big window (not a small panel, not the pill).
    /// - formOpen: a pop-up form (Edit word, a bigger guide picture) lies over it; its own Cancel takes the key.
    /// - composing: a letter is half typed (¨ before a, or an input method); Escape drops that, nothing else.
    /// - dictating: the app listens or writes; Escape then stops the dictation (KeyGesture) and must do nothing else.
    /// - searching: the page's search field holds text.
    public static func action(bigWindow: Bool, formOpen: Bool, composing: Bool, dictating: Bool, searching: Bool) -> Action {
        guard bigWindow, !formOpen, !composing, !dictating else { return .pass }
        return searching ? .clearSearch : .closeWindow
    }
}
