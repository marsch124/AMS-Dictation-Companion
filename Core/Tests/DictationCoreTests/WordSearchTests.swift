import XCTest
@testable import DictationCore

final class WordSearchTests: XCTestCase {
    func testSearchFindsAWordByItselfOrByWhatItWasHeardAs() {
        let words = [
            Word(text: "Göteborg", heardAs: ["yet a boy"]),
            Word(text: "Brixtorp"),
            Word(text: "askew", heardAs: ["rescue", "a skew"]),
        ]
        XCTAssertEqual(WordSearch.matches(words, "").map(\.text), ["Göteborg", "Brixtorp", "askew"])
        XCTAssertEqual(WordSearch.matches(words, "   ").count, 3)
        XCTAssertEqual(WordSearch.matches(words, "goteb").map(\.text), ["Göteborg"])      // capitals and accents
        XCTAssertEqual(WordSearch.matches(words, " RESC ").map(\.text), ["askew"])        // by "Heard as"
        XCTAssertEqual(WordSearch.matches(words, "b").map(\.text), ["Göteborg", "Brixtorp"])   // order kept
        XCTAssertTrue(WordSearch.matches(words, "zzz").isEmpty)
        XCTAssertTrue(WordSearch.matches([Word](), "a").isEmpty)
        XCTAssertEqual(WordSearch.matches([Word(text: "O\u{2019}Brien")], "o'br").count, 1)   // curly = straight apostrophe
    }

    func testSearchFindsTextsAndPhrases() {
        let texts = [TextEntry(text: "Meet me in Malmö", raw: "", language: .en, style: .tidied, app: "Mail", device: "Mac", date: Date())]
        XCTAssertEqual(WordSearch.matches(texts, "malmo").count, 1)
        XCTAssertEqual(WordSearch.matches(texts, "mail").count, 1)      // the app it went to
        XCTAssertEqual(WordSearch.matches(texts, "zzz").count, 0)
        let phrases = [Phrase(name: "my address", text: "Sample Road 1\nSampletown")]
        XCTAssertEqual(WordSearch.matches(phrases, "ADDR").count, 1)
        XCTAssertEqual(WordSearch.matches(phrases, "sampletown").count, 1)   // also below the first line
        XCTAssertEqual(WordSearch.matches(phrases, "").count, 1)
    }

    func testCountBesideTheField() {
        XCTAssertEqual(WordSearch.count(shown: 41, of: 41, typed: "", one: "word"), "41 words")
        XCTAssertEqual(WordSearch.count(shown: 41, of: 41, typed: "  ", one: "word"), "41 words")
        XCTAssertEqual(WordSearch.count(shown: 3, of: 41, typed: "br", one: "word"), "3 of 41 words")
        XCTAssertEqual(WordSearch.count(shown: 0, of: 1, typed: "zz", one: "text"), "0 of 1 text")
        XCTAssertEqual(WordSearch.count(shown: 1, of: 1, typed: "", one: "phrase"), "1 phrase")
    }

    func testEscapeClearsTheSearchFirstThenClosesTheBigWindow() {
        XCTAssertEqual(EscapeKey.action(bigWindow: true, formOpen: false, composing: false, dictating: false, searching: false), .closeWindow)
        XCTAssertEqual(EscapeKey.action(bigWindow: true, formOpen: false, composing: false, dictating: false, searching: true), .clearSearch)
        // Not ours: a small window, an open form (its Cancel takes the key), a half-typed accent.
        XCTAssertEqual(EscapeKey.action(bigWindow: false, formOpen: false, composing: false, dictating: false, searching: true), .pass)
        XCTAssertEqual(EscapeKey.action(bigWindow: true, formOpen: true, composing: false, dictating: false, searching: false), .pass)
        XCTAssertEqual(EscapeKey.action(bigWindow: true, formOpen: false, composing: true, dictating: false, searching: true), .pass)
        // While it listens or writes, Escape stops the dictation and the window stays.
        XCTAssertEqual(EscapeKey.action(bigWindow: true, formOpen: false, composing: false, dictating: true, searching: false), .pass)
    }
}
