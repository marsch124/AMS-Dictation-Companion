import SwiftUI
import DictationCore

/// The parts of the app. Each has its own colour for its headings, buttons and marks (never teal).
enum Part: String, CaseIterable, Identifiable {
    case dictate, texts, words, phrases, styles, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dictate: return "Dictate"
        case .texts: return "Texts"
        case .words: return "My words"
        case .phrases: return "Short phrases"
        case .styles: return "Styles"
        case .settings: return "Settings"
        }
    }
    /// SF Symbol name.
    var symbol: String {
        switch self {
        case .dictate: return "mic"
        case .texts: return "clock.arrow.circlepath"
        case .words: return "character.book.closed"
        case .phrases: return "text.quote"
        case .styles: return "paintbrush"
        case .settings: return "gearshape"
        }
    }
    var colour: Color {
        switch self {
        case .dictate: return .blue
        case .texts: return .purple
        case .words: return .orange
        case .phrases: return .green
        case .styles: return .pink
        case .settings: return .indigo
        }
    }
}

/// The main button of a page or sheet: always full colour, never grey.
struct MainButtonStyle: ButtonStyle {
    var colour: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 7)
            .padding(.horizontal, 14)
            .frame(minHeight: 32)
            .background(colour.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// A second button beside the main one: same size, tinted outline.
struct SideButtonStyle: ButtonStyle {
    var colour: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(colour)
            .padding(.vertical, 7)
            .padding(.horizontal, 14)
            .frame(minHeight: 32)
            .background(colour.opacity(configuration.isPressed ? 0.25 : 0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// A small heading in the part's colour.
struct PartHeading: View {
    var text: String
    var colour: Color
    var body: some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(colour)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Two letters for a language, on a small plate.
struct LanguageTag: View {
    var text: String
    var colour: Color = .secondary
    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(colour)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(colour.opacity(0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

extension View {
    /// A sheet on the Mac needs a size of its own; on iPhone and iPad it is left alone.
    func macSheetSize(width: CGFloat = 440, height: CGFloat = 360) -> some View {
        #if os(macOS)
        return self.frame(minWidth: width, idealWidth: width, minHeight: height, idealHeight: height)
        #else
        return self
        #endif
    }
}

/// The apps the owner has dictated into on this Mac, so the Styles page can offer them.
enum SeenApps {
    private static let key = "seenApps"
    static var all: [(id: String, name: String)] {
        let stored = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        return stored.map { (id: $0.key, name: $0.value) }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    static func note(bundleID: String, name: String) {
        var stored = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        guard stored[bundleID] != name else { return }
        stored[bundleID] = name
        UserDefaults.standard.set(stored, forKey: key)
    }
}

/// Launch words, used for pictures and screen tests. Values are joined with a colon (`-part:texts`):
/// a bare word after a dashed one can reach a Mac app as a file to open, and then no window comes.
enum Launch {
    static let args = ProcessInfo.processInfo.arguments
    private static func value(_ name: String) -> String? {
        let prefix = "-" + name + ":"
        return args.first { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
    }
    /// `-sample`: invented data in memory, nothing read or written, no microphone.
    static var sample: Bool { args.contains("-sample") }
    /// `-part:texts`: the part to open.
    static var part: Part? { value("part").flatMap(Part.init(rawValue:)) }
    /// `-show:guide` or `-show:news`: opens that page inside Settings.
    static var show: String? { value("show") }
    /// `-night` / `-day`: forces the look (the Mac has no other way from outside).
    static var scheme: ColorScheme? { args.contains("-night") ? .dark : args.contains("-day") ? .light : nil }
    /// `-notice:looking|waiting|damaged`: shows that iCloud notice above the page (pictures).
    static var notice: Store.FileState? {
        switch value("notice") {
        case "looking": return .looking
        case "waiting": return .waiting
        case "damaged": return .damaged
        default: return nil
        }
    }
    /// `-pillDemo:listening|locked|working|copied`: the Dictate page shows the pill in that state.
    static var pillDemo: String? { value("pillDemo") }
}
