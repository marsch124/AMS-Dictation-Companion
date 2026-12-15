import XCTest
@testable import DictationCore

final class CapitalsTests: XCTestCase {
    func testCapitalOnlyAtTheStartOfASentence() {
        func adj(_ text: String, _ before: String?, _ lang: Language = .en) -> String {
            Capitals.adjust(text, before: before, language: lang, keep: ["PARAGON", "Epan"])
        }
        XCTAssertEqual(adj("That is fine", "I think "), "that is fine")
        XCTAssertEqual(adj("And then", "milk, eggs,"), "and then")
        XCTAssertEqual(adj("That is fine", "Done. "), "That is fine")
        XCTAssertEqual(adj("That is fine", "Really?\" "), "That is fine")
        XCTAssertEqual(adj("That is fine", "first line\n"), "That is fine")
        XCTAssertEqual(adj("That is fine", ""), "That is fine")          // empty box
        XCTAssertEqual(adj("That is fine", nil), "That is fine")         // box not read
        XCTAssertEqual(adj("I think so", "and "), "I think so")
        XCTAssertEqual(adj("I'm here", "and "), "I'm here")
        XCTAssertEqual(adj("NASA said", "and "), "NASA said")
        XCTAssertEqual(adj("Epan is clean", "and "), "Epan is clean")    // My words
        XCTAssertEqual(adj("Haus ist groß", "das ", .de), "Haus ist groß") // German nouns
        XCTAssertEqual(adj("Buy milk", "list\n- "), "Buy milk")           // list item
        XCTAssertEqual(adj("Buy milk", "1. "), "Buy milk")
        XCTAssertEqual(adj("Monday works", "and "), "Monday works")
        XCTAssertEqual(adj("Och sedan", "mjölk, ", .sv), "och sedan")
    }
}
