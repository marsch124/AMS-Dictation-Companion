import XCTest
@testable import DictationCore

// One small data test per safety rule of the shared file. Everything here is invented.
final class StoreSafetyTests: XCTestCase {
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000.123)
    let wid = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!

    // Rule 6: the same time on both sides gives the same record whichever side comes first.
    func testTieBreakDoesNotDependOnArgumentOrder() {
        let a = Library(words: [Word(id: wid, text: "Alpha", changed: t0)])
        let b = Library(words: [Word(id: wid, text: "Beta", changed: t0)])
        XCTAssertEqual(a.merged(with: b).words, b.merged(with: a).words)
        XCTAssertEqual(a.merged(with: b).words.count, 1)
    }
    func testNewerChangeWinsAndUnknownRecordsStay() {
        let old = Word(id: wid, text: "Old", changed: t0)
        let new = Word(id: wid, text: "New", changed: t0.addingTimeInterval(5))
        let other = Word(text: "Other", changed: t0)
        let m = Library(words: [new]).merged(with: Library(words: [old, other]))
        XCTAssertEqual(m.words.first { $0.id == wid }?.text, "New")
        XCTAssertEqual(m.words.count, 2)
    }

    // Rule 3: one damaged entry does not empty the list, and is written back exactly as it was.
    func testDamagedEntryIsKeptAndTheRestIsRead() throws {
        let json = """
        {"formatVersion":1,"words":[
          {"id":"00000000-0000-4000-8000-000000000001","text":"Fine","heardAs":[],"changed":"2026-11-30T10:00:00.000Z","removed":false},
          {"id":"00000000-0000-4000-8000-000000000002","text":42,"heardAs":[],"changed":"2026-11-30T10:00:00.000Z","removed":false}
        ],"phrases":[],"appStyles":[],"texts":[]}
        """
        let file = try LibraryFile.decode(Data(json.utf8))
        XCTAssertEqual(file.library.words.map(\.text), ["Fine"])
        XCTAssertEqual(file.unreadable["words"]?.count, 1)
        let back = try LibraryFile.decode(file.encoded())
        XCTAssertEqual(back.unreadable, file.unreadable)
        XCTAssertEqual(back.library.words, file.library.words)
        // and a merge with a file that has none of it keeps it
        XCTAssertEqual(LibraryFile().merged(with: file).unreadable, file.unreadable)
    }

    // Rule 3: an entry without an id never gets a made-up id; it stays as it is, load after load.
    func testEntryWithoutIdStaysTheSame() throws {
        let json = #"{"formatVersion":1,"words":[{"text":"No id","heardAs":[],"changed":"2026-11-30T10:00:00.000Z","removed":false}],"phrases":[],"appStyles":[],"texts":[]}"#
        let one = try LibraryFile.decode(Data(json.utf8))
        let two = try LibraryFile.decode(one.encoded())
        XCTAssertTrue(one.library.words.isEmpty)
        XCTAssertEqual(one.unreadable, two.unreadable)
        XCTAssertEqual(try two.encoded(), try LibraryFile.decode(two.encoded()).encoded())
    }

    // Rule 2: a restore stamps every record "now"; what is not in the copy is removed with a tombstone.
    func testRestoreStampsNowAndTombstonesTheRest() {
        let now = t0.addingTimeInterval(1000)
        let inCopy = Word(id: wid, text: "Back", changed: t0)
        let notInCopy = Word(text: "Newer than copy", changed: t0.addingTimeInterval(500))
        let r = Library.restored(copy: Library(words: [inCopy]), current: Library(words: [notInCopy]), now: now)
        XCTAssertEqual(r.words.count, 2)
        XCTAssertTrue(r.words.allSatisfy { $0.changed == now })
        XCTAssertFalse(r.words.first { $0.id == wid }!.removed)
        XCTAssertTrue(r.words.first { $0.id == notInCopy.id }!.removed)
        // the restore beats the newer version the other device still holds
        let other = Library(words: [Word(id: wid, text: "Unwanted", changed: t0.addingTimeInterval(500))])
        XCTAssertEqual(r.merged(with: other).words.first { $0.id == wid }?.text, "Back")
    }

    // Rule 4: removed and old texts lose their content but stay as removed records; nothing is dropped.
    func testPruneEmptiesContentAndKeepsTheTombstone() {
        let now = t0
        let day: TimeInterval = 86_400
        let fresh = TextEntry(text: "keep me", raw: "keep me", language: .en, style: .tidied, device: "Mac", date: now.addingTimeInterval(-day), changed: now)
        let old = TextEntry(text: "too old", raw: "too old", language: .en, style: .tidied, device: "Mac", date: now.addingTimeInterval(-31 * day), changed: now.addingTimeInterval(-31 * day))
        let gone = TextEntry(text: "deleted", raw: "deleted", language: .sv, style: .short, device: "iPhone", date: now, changed: now, removed: true)
        let p = Library(texts: [fresh, old, gone]).pruned(now: now)
        XCTAssertEqual(p.texts.count, 3)
        XCTAssertEqual(p.texts[0].text, "keep me")
        for e in p.texts.dropFirst() { XCTAssertTrue(e.removed); XCTAssertEqual(e.text, ""); XCTAssertEqual(e.raw, "") }
        XCTAssertEqual(p.texts[1].changed, old.date.addingTimeInterval(30 * day).toMillisecond)
        XCTAssertEqual(p.pruned(now: now), p, "pruning twice changes nothing")
        XCTAssertEqual(p.pruned(now: now.addingTimeInterval(400 * day)).texts.count, 3, "tombstones stay for good")
    }

    // Rule 6: dates are written with milliseconds and come back exactly.
    func testMillisecondRoundTrip() throws {
        var lib = Library()
        for i in 0..<2000 {
            lib.words.append(Word(text: "w\(i)", changed: Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(i) * 0.001 + 0.0004).toMillisecond))
        }
        let data = try lib.encoded()
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains(".123Z") || String(decoding: data, as: UTF8.self).contains("Z\""))
        XCTAssertEqual(try Library.decodeTolerant(data), lib)
        let one = Library(words: [Word(id: wid, text: "x", changed: t0.toMillisecond)])
        XCTAssertTrue(String(decoding: try one.encoded(), as: UTF8.self).contains(".123Z"))
    }

    // Rule 5 (the data side): a library made offline merges into the shared one without losing either.
    func testOfflineRecordsMergeIntoShared() {
        let offline = Library(phrases: [Phrase(name: "made offline", text: "x", changed: t0)])
        let shared = Library(words: [Word(text: "from iCloud", changed: t0)])
        let m = shared.merged(with: offline)
        XCTAssertEqual(m.words.count, 1); XCTAssertEqual(m.phrases.count, 1)
    }

    func testSampleIsInventedAndShapedAsAsked() {
        let s = Library.sample
        XCTAssertEqual(s.words.count, 6); XCTAssertEqual(s.phrases.count, 4)
        XCTAssertEqual(s.appStyles.count, 2); XCTAssertEqual(s.texts.count, 10)
        XCTAssertEqual(s.pruned(), s, "no sample text is older than the keep time")
    }
}
