import XCTest
@testable import DictationCore

final class KeyboardHandoffTests: XCTestCase {
    func testHandoffRoundTripFreshnessAndLink() {
        let made = Date(timeIntervalSince1970: 1_000_000)
        let handoff = KeyboardHandoff(text: "See you at Brixtorp at six.", made: made)
        XCTAssertEqual(KeyboardHandoff.decode(handoff.encoded()), handoff)
        XCTAssertNil(KeyboardHandoff.decode(Data("nonsense".utf8)))
        XCTAssertTrue(handoff.isFresh(now: made.addingTimeInterval(9 * 60)))
        XCTAssertFalse(handoff.isFresh(now: made.addingTimeInterval(11 * 60)))
        XCTAssertFalse(KeyboardHandoff(text: "", made: made).isFresh(now: made))

        let link = KeyboardHandoff.link(style: .polite)
        XCTAssertEqual(link.absoluteString, "amsdictation://keyboard?style=polite")
        XCTAssertEqual(KeyboardHandoff.request(from: link), .polite)
        XCTAssertEqual(KeyboardHandoff.request(from: URL(string: "amsdictation://keyboard")!), .tidied)
        XCTAssertNil(KeyboardHandoff.request(from: URL(string: "https://example.com")!))
    }
}
