import Foundation

// How two copies of the library become one, and how old texts leave.
// Per record: the newer `changed` wins; two different versions with the very same time are settled by their
// written-out text, never by which side was given first, so every device ends with the same record.

protocol Stamped: Codable, Equatable, Identifiable where ID: Hashable {
    var id: ID { get set }
    var changed: Date { get set }
    var removed: Bool { get set }
}
extension Word: Stamped {}
extension Phrase: Stamped {}
extension AppStyle: Stamped {}
extension TextEntry: Stamped {}

private func tieKey<T: Stamped>(_ r: T) -> String {
    ((try? JSONEncoder.line.encode(r)).flatMap { String(data: $0, encoding: .utf8) }) ?? ""
}

/// Newest change per record wins; records only one side knows are kept. Order: a's order, then b's new ones.
func mergeRecords<T: Stamped>(_ a: [T], _ b: [T]) -> [T] {
    var byID: [T.ID: T] = [:]
    var order: [T.ID] = []
    for r in a { if byID[r.id] == nil { order.append(r.id) }; byID[r.id] = r }
    for r in b {
        if let have = byID[r.id] {
            let (rc, hc) = (r.changed.toMillisecond, have.changed.toMillisecond)
            if rc > hc { byID[r.id] = r }
            else if rc == hc, tieKey(r) > tieKey(have) { byID[r.id] = r }
        } else { byID[r.id] = r; order.append(r.id) }
    }
    return order.compactMap { byID[$0] }
}

/// 0.18: words merge like every record, but the "fixed" count is the higher of both sides — counting never
/// changes `changed`, so it can never undo a spelling edit made on another device.
func mergeWords(_ a: [Word], _ b: [Word]) -> [Word] {
    var most: [UUID: Int] = [:]
    for w in a + b { most[w.id] = max(most[w.id] ?? 0, w.fixed) }
    return mergeRecords(a, b).map { var w = $0; w.fixed = most[w.id] ?? w.fixed; return w }
}

public extension Library {
    /// Two libraries as one. Never loses a record; the same result whichever is `self`.
    func merged(with other: Library) -> Library {
        Library(formatVersion: max(formatVersion, other.formatVersion),
                words: mergeWords(words, other.words),
                phrases: mergeRecords(phrases, other.phrases),
                appStyles: mergeRecords(appStyles, other.appStyles),
                texts: mergeRecords(texts, other.texts))
    }

    /// Removed texts and texts older than `Keep.days` lose their content (`text` and `raw` become "") and stay as
    /// removed records for good — the empty tombstone is what tells the other devices. Same answer on every device:
    /// an old text's `changed` becomes the moment it expired (or later), never "now".
    func pruned(now: Date = .stamp) -> Library {
        var out = self
        let keep = TimeInterval(Keep.days) * 86_400
        for i in out.texts.indices {
            let t = out.texts[i]
            let expired = now.timeIntervalSince(t.date) > keep
            guard t.removed || expired else { continue }
            if t.removed && t.text.isEmpty && t.raw.isEmpty { continue }
            out.texts[i].text = ""
            out.texts[i].raw = ""
            if !t.removed {
                out.texts[i].removed = true
                out.texts[i].changed = max(t.changed, t.date.addingTimeInterval(keep)).toMillisecond
            }
        }
        return out
    }

    /// A restore from a safety copy that HOLDS on every device: each record of the copy is stamped "now", so it wins
    /// over the newer versions the other devices still have; records that exist now but not in the copy are removed
    /// with a tombstone (never silently dropped). Old texts are then emptied again by `pruned`.
    static func restored(copy: Library, current: Library, now: Date = .stamp) -> Library {
        func go<T: Stamped>(_ c: [T], _ cur: [T]) -> [T] {
            var list = c
            let inCopy = Set(c.map(\.id))
            for i in list.indices { list[i].changed = now }
            for var r in cur where !inCopy.contains(r.id) { r.removed = true; r.changed = now; list.append(r) }
            return list
        }
        return Library(formatVersion: max(copy.formatVersion, current.formatVersion),
                       words: go(copy.words, current.words), phrases: go(copy.phrases, current.phrases),
                       appStyles: go(copy.appStyles, current.appStyles), texts: go(copy.texts, current.texts)).pruned(now: now)
    }
}

public extension LibraryFile {
    /// Two files as one: records merged, unreadable entries of both kept (once each).
    func merged(with other: LibraryFile) -> LibraryFile {
        var bad = unreadable
        for (key, list) in other.unreadable {
            var have = bad[key] ?? []
            for raw in list where !have.contains(raw) { have.append(raw) }
            bad[key] = have
        }
        return LibraryFile(library: library.merged(with: other.library), unreadable: bad)
    }
    func pruned(now: Date = .stamp) -> LibraryFile { LibraryFile(library: library.pruned(now: now), unreadable: unreadable) }
    static func restored(copy: LibraryFile, current: LibraryFile, now: Date = .stamp) -> LibraryFile {
        LibraryFile(library: Library.restored(copy: copy.library, current: current.library, now: now),
                    unreadable: copy.merged(with: current).unreadable)
    }
}
