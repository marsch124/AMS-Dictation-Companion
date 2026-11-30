import Foundation

// Careful reading and writing of the one shared file (ported from AMS Health Mgt's proven store).
//
// The rule: a record that CAN be read is read; a record that CANNOT be read (a wrong kind of value, a missing id,
// something a newer version wrote) is kept exactly as it stands in the file and written back untouched. It is never
// replaced by defaults, never given a new random id, and never makes the rest of its list vanish.

/// Any JSON value, kept exactly — for entries this version cannot read.
public enum JSONValue: Codable, Equatable, Sendable {
    case null, bool(Bool), number(Double), string(String), array([JSONValue]), object([String: JSONValue])
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .number(let v): if v == v.rounded(), abs(v) < 9_007_199_254_740_992 { try c.encode(Int64(v)) } else { try c.encode(v) }
        case .string(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }
    /// This value as a record, or nil when it is not one this version can read.
    func decoded<T: Decodable>(_ type: T.Type) -> T? {
        guard let bytes = try? JSONEncoder().encode(self) else { return nil }
        return try? JSONDecoder.dictation.decode(T.self, from: bytes)
    }
}

public extension Date {
    /// A moment cut to whole milliseconds — what the file holds. Stamps are made with this, so a record read back
    /// from the file is exactly equal to the one in memory.
    var toMillisecond: Date { Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate * 1000).rounded() / 1000) }
    /// Now, in whole milliseconds.
    static var stamp: Date { Date().toMillisecond }
}

enum Moment {
    /// "2026-11-30T14:05:09.123Z" — always with milliseconds.
    static func text(_ date: Date) -> String {
        // Cut to the millisecond, then aim at the middle of it so the text can never come out one millisecond short.
        let ms = (date.timeIntervalSince1970 * 1000).rounded()
        let middle = Date(timeIntervalSince1970: (ms + 0.25) / 1000)
        return Date.ISO8601FormatStyle(includingFractionalSeconds: true).format(middle)
    }
}

public extension JSONDecoder {
    /// Reads moments with or without parts of a second (older files have none).
    static var dictation: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            let text = try dec.singleValueContainer().decode(String.self)
            if let v = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return v.toMillisecond }
            if let v = try? Date(text, strategy: Date.ISO8601FormatStyle()) { return v.toMillisecond }
            throw DecodingError.dataCorrupted(.init(codingPath: dec.codingPath, debugDescription: "not a moment: \(text)"))
        }
        return d
    }
}
public extension JSONEncoder {
    private static func moments(_ e: JSONEncoder) {
        e.dateEncodingStrategy = .custom { date, enc in
            var c = enc.singleValueContainer()
            try c.encode(Moment.text(date))
        }
    }
    /// The file: readable, steady order of keys.
    static var dictation: JSONEncoder { let e = JSONEncoder(); moments(e); e.outputFormatting = [.sortedKeys, .prettyPrinted]; return e }
    /// One line, steady: used to settle two versions with the very same time.
    static var line: JSONEncoder { let e = JSONEncoder(); moments(e); e.outputFormatting = [.sortedKeys]; return e }
}

/// What is in the shared file: the library plus every entry this version could not read (kept as it was).
public struct LibraryFile: Codable, Equatable, Sendable {
    public var library: Library
    /// Per list name ("words", "phrases", "appStyles", "texts"), the entries that could not be read.
    public var unreadable: [String: [JSONValue]]

    public init(library: Library = Library(), unreadable: [String: [JSONValue]] = [:]) {
        self.library = library; self.unreadable = unreadable
    }

    /// Nothing at all (no record, no unreadable entry): such a file is never written, it could only replace something.
    public var holdsNothing: Bool {
        library.words.isEmpty && library.phrases.isEmpty && library.appStyles.isEmpty && library.texts.isEmpty
            && unreadable.values.allSatisfy(\.isEmpty)
    }
    /// How many entries could not be read (for a note on the screen, if ever wanted).
    public var unreadableCount: Int { unreadable.values.reduce(0) { $0 + $1.count } }

    enum Keys: String, CodingKey { case formatVersion, words, phrases, appStyles, texts }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        var lib = Library(formatVersion: try c.decodeIfPresent(Int.self, forKey: .formatVersion) ?? 1)
        var bad: [String: [JSONValue]] = [:]
        func list<T: Decodable>(_ key: Keys) throws -> [T] {
            let (items, unread) = try LibraryFile.lossy(c, key) as ([T], [JSONValue])
            if !unread.isEmpty { bad[key.rawValue] = unread }
            return items
        }
        lib.words = try list(.words)
        lib.phrases = try list(.phrases)
        lib.appStyles = try list(.appStyles)
        lib.texts = try list(.texts)
        self.library = lib
        self.unreadable = bad
    }

    /// A list read element by element: what cannot be read is handed back untouched.
    private static func lossy<T: Decodable>(_ c: KeyedDecodingContainer<Keys>, _ key: Keys) throws -> ([T], [JSONValue]) {
        guard c.contains(key) else { return ([], []) }
        guard var list = try? c.nestedUnkeyedContainer(forKey: key) else {
            // The key holds something that is not a list: keep it whole.
            if let raw = try? c.decode(JSONValue.self, forKey: key), raw != .null { return ([], [raw]) }
            return ([], [])
        }
        var items: [T] = [], bad: [JSONValue] = []
        while !list.isAtEnd {
            let raw = try list.decode(JSONValue.self)
            if raw == .null { continue }
            if let item = raw.decoded(T.self) { items.append(item) } else { bad.append(raw) }
        }
        return (items, bad)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(library.formatVersion, forKey: .formatVersion)
        func put<T: Encodable>(_ items: [T], _ key: Keys) throws {
            var list = c.nestedUnkeyedContainer(forKey: key)
            for i in items { try list.encode(i) }
            for raw in unreadable[key.rawValue] ?? [] { try list.encode(raw) }
        }
        try put(library.words, .words)
        try put(library.phrases, .phrases)
        try put(library.appStyles, .appStyles)
        try put(library.texts, .texts)
    }

    /// The file's bytes.
    public func encoded() throws -> Data { try JSONEncoder.dictation.encode(self) }
    /// Reads a file's bytes. Throws when the file is not a library at all (then it counts as damaged).
    public static func decode(_ data: Data) throws -> LibraryFile { try JSONDecoder.dictation.decode(LibraryFile.self, from: data) }
}

public extension Library {
    /// Reads a library from bytes; entries that cannot be read are dropped here (use `LibraryFile` to keep them).
    static func decodeTolerant(_ data: Data) throws -> Library { try LibraryFile.decode(data).library }
    func encoded() throws -> Data { try LibraryFile(library: self).encoded() }
}
