import XCTest
@testable import DictationCore

final class JoinerTests: XCTestCase {
    func testSpaceOnlyForTheSameAppWithinAMinute() {
        let t = Date(timeIntervalSince1970: 1_000)
        XCTAssertTrue(Joiner.needsSpace(previousApp: "Notes", previousAt: t, app: "Notes", now: t + 30, text: "Okay"))
        XCTAssertFalse(Joiner.needsSpace(previousApp: "Notes", previousAt: t, app: "Mail", now: t + 30, text: "Okay"))
        XCTAssertFalse(Joiner.needsSpace(previousApp: "Notes", previousAt: t, app: "Notes", now: t + 61, text: "Okay"))
        XCTAssertFalse(Joiner.needsSpace(previousApp: "Notes", previousAt: t, app: "Notes", now: t + 5, text: ", and Annika"))
        XCTAssertFalse(Joiner.needsSpace(previousApp: nil, previousAt: nil, app: "Notes", now: t, text: "Okay"))
    }

    func testTailKeepsTheLastWords() {
        XCTAssertEqual(Joiner.tail("vi ses på Brixtorp"), "vi ses på Brixtorp")
        XCTAssertEqual(Joiner.tail("one two three four five six seven eight nine", words: 3), "…seven eight nine")
        XCTAssertEqual(Joiner.tail("  "), "")
    }

    func testTwoLinesShowsTheLastTwo() {
        XCTAssertEqual(Joiner.twoLines("").newest, "")
        let one = Joiner.twoLines("please send me the report")
        XCTAssertEqual(one.older, ""); XCTAssertEqual(one.newest, "please send me the report")
        let two = Joiner.twoLines("please send me the report before driving to the meeting")
        XCTAssertEqual(two.older, "please send me the report"); XCTAssertEqual(two.newest, "before driving to the meeting")
        let three = Joiner.twoLines("aaaa bbbb cccc dddd", width: 8)
        XCTAssertEqual(three.older, "cccc"); XCTAssertEqual(three.newest, "dddd")
        XCTAssertEqual(Joiner.newestLineStart("please send me the report before driving to the meeting"), 5)
        XCTAssertEqual(Joiner.newestLineStart("one two"), 0)
    }
}
