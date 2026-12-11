import XCTest
@testable import DictationCore

final class StartCheckTests: XCTestCase {
    func testProblemsAndLimits() {
        let fine = StartCheck.Findings(microphoneAllowed: true, microphoneFound: true, keysWatched: true,
                                       typingAllowed: true, languagesMissing: [])
        XCTAssertTrue(StartCheck.problems(fine).isEmpty)
        var bad = fine
        bad.microphoneAllowed = false
        bad.microphoneFound = false
        bad.languagesMissing = ["German", "No language"]
        XCTAssertEqual(StartCheck.problems(bad), ["The microphone is not allowed", "German is not on this Mac yet", "No language is ready on this Mac yet"])
        XCTAssertEqual(StuckLimit.writing(seconds: 0), 15)
        XCTAssertEqual(StuckLimit.writing(seconds: 60), 30)
        XCTAssertEqual(StuckLimit.listening, 300)
        // Time up while holding: letting go later does nothing.
        var gesture = KeyGesture()
        XCTAssertEqual(gesture.handle(.down, at: 0), [.start])
        gesture.timeUp()
        XCTAssertFalse(gesture.isListening)
        XCTAssertEqual(gesture.handle(.up, at: 400), [])
    }
}
