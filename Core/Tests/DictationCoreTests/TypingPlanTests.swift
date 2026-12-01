import XCTest
@testable import DictationCore

final class TypingPlanTests: XCTestCase {
    func testChunksOfTwentyAndLineBreaks() {
        let steps = TypingPlan.steps(for: "Hej Annika, vi ses på Brixtorp i morgon.\n• Bröd 👍🏽")
        let texts = steps.compactMap { if case .text(let t) = $0 { return t } else { return nil } }
        XCTAssertTrue(texts.allSatisfy { $0.utf16.count <= TypingPlan.chunk })
        XCTAssertEqual(texts.joined(), "Hej Annika, vi ses på Brixtorp i morgon.• Bröd 👍🏽")
        XCTAssertEqual(steps.filter { $0 == .newLine }.count, 1)
        XCTAssertEqual(TypingPlan.steps(for: ""), [])
    }
}
