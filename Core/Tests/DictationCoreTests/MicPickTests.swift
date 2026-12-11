import XCTest
@testable import DictationCore

final class MicPickTests: XCTestCase {
    /// 0.17: the microphone Dictation uses, and the sound-check verdict.
    func testMicPickAndVerdict() {
        let own = MicPick.Mic(id: "own", name: "MacBook Pro Microphone", isBuiltIn: true)
        let pods = MicPick.Mic(id: "pods", name: "AirPods Max", isBuiltIn: false)
        let mics = [own, pods]
        XCTAssertEqual(MicPick.resolve(choice: "builtIn", chosenID: nil, mics: mics, systemID: "pods"), "own")
        // 0.20: the old Sound-settings choice now means the Mac's own microphone.
        XCTAssertEqual(MicPick.resolve(choice: "system", chosenID: nil, mics: mics, systemID: "pods"), "own")
        XCTAssertEqual(MicPick.resolve(choice: "device", chosenID: "pods", mics: mics, systemID: "own"), "pods")
        // A picked microphone that is gone falls back to the Mac's own.
        XCTAssertEqual(MicPick.resolve(choice: "device", chosenID: "gone", mics: mics, systemID: "pods"), "own")
        XCTAssertEqual(MicPick.resolve(choice: "system", chosenID: nil, mics: [pods], systemID: nil), "pods")
        XCTAssertEqual(MicPick.resolve(choice: "system", chosenID: nil, mics: mics, systemID: "virtual"), "own")
        XCTAssertEqual(MicPick.verdict(peak: -160), .silent)
        XCTAssertEqual(MicPick.verdict(peak: -55), .quiet)
        XCTAssertEqual(MicPick.verdict(peak: -20), .clear)
    }

    func testMicPillNotYourPickAndShortName() {
        XCTAssertTrue(MicPick.isNotYourPick(choice: "device", chosenID: "dji", usedID: "own"))
        XCTAssertFalse(MicPick.isNotYourPick(choice: "device", chosenID: "dji", usedID: "dji"))
        XCTAssertFalse(MicPick.isNotYourPick(choice: "builtIn", chosenID: "dji", usedID: "own"))
        XCTAssertFalse(MicPick.isNotYourPick(choice: "system", chosenID: nil, usedID: "own"))
        XCTAssertEqual(MicPick.shortName("MacBook Pro Microphone"), "MacBook Pro mic")
        XCTAssertEqual(MicPick.shortName("AirPods Max - Find My"), "AirPods Max")
        XCTAssertEqual(MicPick.shortName("A very long microphone name here"), "A very long microphon…")
    }
}
