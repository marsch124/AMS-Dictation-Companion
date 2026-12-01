import Foundation

/// The iPhone/iPad keyboard (0.4). Apple does not let a keyboard use the microphone, so the keyboard opens the app
/// with `amsdictation://keyboard?style=<style>`; the app listens, writes the text as a hand-over, and the keyboard
/// puts it in when the owner comes back. The hand-over waits at most `freshFor`.
public struct KeyboardHandoff: Codable, Equatable, Sendable {
    public var id: UUID
    public var text: String
    public var made: Date

    public static let freshFor: TimeInterval = 10 * 60
    public static let scheme = "amsdictation"
    public static let host = "keyboard"

    public init(id: UUID = UUID(), text: String, made: Date = Date()) {
        self.id = id
        self.text = text
        self.made = made
    }

    /// Only a text made in the last 10 minutes is put in; an old one is dropped.
    public func isFresh(now: Date = Date()) -> Bool {
        let age = now.timeIntervalSince(made)
        return age >= -60 && age <= Self.freshFor && !text.isEmpty
    }

    public func encoded() -> Data { (try? JSONEncoder().encode(self)) ?? Data() }
    public static func decode(_ data: Data?) -> KeyboardHandoff? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(KeyboardHandoff.self, from: data)
    }

    /// The link the keyboard opens.
    public static func link(style: Style) -> URL {
        URL(string: "\(scheme)://\(host)?style=\(style.rawValue)")!
    }

    /// The style asked for by a keyboard link, or nil when the link is not the keyboard's.
    public static func request(from url: URL) -> Style? {
        guard url.scheme == scheme, url.host == host else { return nil }
        let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "style" })?.value
        return raw.flatMap(Style.init(rawValue:)) ?? .tidied
    }
}
