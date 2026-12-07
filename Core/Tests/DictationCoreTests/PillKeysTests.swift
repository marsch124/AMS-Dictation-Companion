import XCTest
@testable import DictationCore

final class PillKeysTests: XCTestCase {
    /// 0.16.3: Fix a word is ⌃⌥Ä, never again ⌃⌥F (key code 3), which AMS Hand Over uses for "Capture full screen".
    func testFixIsAUmlautAndNotHandOversF() {
        XCTAssertEqual(PillKeys.fix, 39)
        XCTAssertEqual(PillKeys.undo, 6)
        XCTAssertNotEqual(PillKeys.fix, PillKeys.undo)
        XCTAssertEqual(PillKeys.fixLabel, "⌃⌥Ä")
        XCTAssertEqual(PillKeys.undoLabel, "⌃⌥Z")
        // AMS Hand Over's default global keys: Q 12, W 13, F 3, T 17, R 15.
        for handOver in [12, 13, 3, 17, 15] as [Int64] { XCTAssertFalse(PillKeys.isPillKey(handOver)) }
        XCTAssertTrue(PillKeys.isPillKey(39)); XCTAssertTrue(PillKeys.isPillKey(6))
    }
}
