import Foundation

/// The three languages the app listens in.
public enum Language: String, Codable, CaseIterable, Sendable, Identifiable {
    case en, sv, de
    public var id: String { rawValue }
    /// The locale handed to Apple's listening.
    public var localeID: String {
        switch self { case .en: return "en-GB"; case .sv: return "sv-SE"; case .de: return "de-DE" }
    }
    public var name: String {
        switch self { case .en: return "English"; case .sv: return "Svenska"; case .de: return "Deutsch" }
    }
    /// Two letters for the pill and the history rows.
    public var short: String { rawValue.uppercased() }
}

/// What the owner picked in Settings: one language, or "work it out from what I said".
public enum LanguageChoice: String, Codable, CaseIterable, Sendable, Identifiable {
    case auto, en, sv, de
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .auto: return "Automatic"
        case .en: return Language.en.name
        case .sv: return Language.sv.name
        case .de: return Language.de.name
        }
    }
    public var short: String { self == .auto ? "AUTO" : rawValue.uppercased() }
    public var language: Language? { Language(rawValue: rawValue) }
    /// The languages to listen in for this choice.
    public var candidates: [Language] { language.map { [$0] } ?? Language.allCases }
    public var next: LanguageChoice {
        let all = LanguageChoice.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}

/// How the spoken words come out as text.
public enum Style: String, Codable, CaseIterable, Sendable, Identifiable {
    case tidied, short, polite, notes, asSpoken
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .tidied: return "Tidied"
        case .short: return "Short"
        case .polite: return "Polite"
        case .notes: return "Notes"
        case .asSpoken: return "As spoken"
        }
    }
    /// One line for the style list.
    public var hint: String {
        switch self {
        case .tidied: return "Your own words, without “um”, with commas and full stops. Instant."
        case .short: return "Brief and relaxed, for messages."
        case .polite: return "Full sentences and paragraphs, for mail."
        case .notes: return "Bullet points, for notes."
        case .asSpoken: return "Every word as you said it."
        }
    }
    /// SF Symbol name.
    public var symbol: String {
        switch self {
        case .tidied: return "sparkles"
        case .short: return "bubble.left"
        case .polite: return "envelope"
        case .notes: return "list.bullet"
        case .asSpoken: return "quote.opening"
        }
    }
    /// Short, Polite and Notes are rewritten by Apple's writing help (a few seconds); Tidied and As spoken are
    /// done by the rules alone (instant) — his pick, 1 Dec 2026.
    public var usesWritingHelp: Bool { self == .short || self == .polite || self == .notes }

    public var next: Style {
        let all = Style.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}

/// "My words": a name or special word that must be spelled exactly like this.
public struct Word: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var text: String
    /// What the listening tends to write instead ("shop bower"), each replaced by `text`.
    public var heardAs: [String]
    public var changed: Date
    public var removed: Bool
    /// 0.18: how many dictations this word has fixed (a "heard as" spelling swapped for it). Older files have none.
    public var fixed: Int
    public init(id: UUID = UUID(), text: String, heardAs: [String] = [], changed: Date = Date(), removed: Bool = false, fixed: Int = 0) {
        self.id = id; self.text = text; self.heardAs = heardAs; self.changed = changed; self.removed = removed; self.fixed = fixed
    }
    enum CodingKeys: String, CodingKey { case id, text, heardAs, changed, removed, fixed }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        text = try c.decode(String.self, forKey: .text)
        heardAs = try c.decodeIfPresent([String].self, forKey: .heardAs) ?? []
        changed = try c.decode(Date.self, forKey: .changed)
        removed = try c.decodeIfPresent(Bool.self, forKey: .removed) ?? false
        fixed = try c.decodeIfPresent(Int.self, forKey: .fixed) ?? 0
    }
}

/// "Short phrases": say the short name, get the long text.
public struct Phrase: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var text: String
    public var changed: Date
    public var removed: Bool
    public init(id: UUID = UUID(), name: String, text: String, changed: Date = Date(), removed: Bool = false) {
        self.id = id; self.name = name; self.text = text; self.changed = changed; self.removed = removed
    }
}

/// The style the owner chose for one app. `id` is the app's bundle identifier.
public struct AppStyle: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var appName: String
    public var style: Style
    public var changed: Date
    public var removed: Bool
    public init(id: String, appName: String, style: Style, changed: Date = Date(), removed: Bool = false) {
        self.id = id; self.appName = appName; self.style = style; self.changed = changed; self.removed = removed
    }
}

/// One dictated text, kept for 30 days. The voice recording itself is never kept.
public struct TextEntry: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var text: String
    /// What the listening heard, before tidying.
    public var raw: String
    public var language: Language
    public var style: Style
    /// The app the text went to ("Mail"), or "" for the page inside the app.
    public var app: String
    /// "Mac", "iPhone" or "iPad".
    public var device: String
    public var date: Date
    public var changed: Date
    public var removed: Bool
    public init(id: UUID = UUID(), text: String, raw: String, language: Language, style: Style, app: String = "",
                device: String, date: Date = Date(), changed: Date = Date(), removed: Bool = false) {
        self.id = id; self.text = text; self.raw = raw; self.language = language; self.style = style
        self.app = app; self.device = device; self.date = date; self.changed = changed; self.removed = removed
    }
}

/// Everything the app keeps: one file in iCloud Drive, merged per record between the devices.
public struct Library: Codable, Equatable, Sendable {
    public var formatVersion: Int
    public var words: [Word]
    public var phrases: [Phrase]
    public var appStyles: [AppStyle]
    public var texts: [TextEntry]
    public init(formatVersion: Int = 1, words: [Word] = [], phrases: [Phrase] = [], appStyles: [AppStyle] = [], texts: [TextEntry] = []) {
        self.formatVersion = formatVersion; self.words = words; self.phrases = phrases; self.appStyles = appStyles; self.texts = texts
    }
    /// What the screens show: nothing removed, lists in a steady order.
    public var liveWords: [Word] { words.filter { !$0.removed }.sorted { $0.text.localizedCaseInsensitiveCompare($1.text) == .orderedAscending } }
    public var livePhrases: [Phrase] { phrases.filter { !$0.removed }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }
    public var liveAppStyles: [AppStyle] { appStyles.filter { !$0.removed }.sorted { $0.appName.localizedCaseInsensitiveCompare($1.appName) == .orderedAscending } }
    public var liveTexts: [TextEntry] { texts.filter { !$0.removed }.sorted { $0.date > $1.date } }
}

public enum Keep {
    /// Dictated texts stay this long, then they go.
    public static let days = 30
}
