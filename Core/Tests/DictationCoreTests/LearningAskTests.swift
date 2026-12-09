import XCTest
@testable import DictationCore

/// 0.18: ask before learning everyday words, say what was learned, count fixes.
final class LearningAskTests: XCTestCase {
    func testAsksOnlyForEverydayWords() {
        let known: Set<String> = ["there", "send", "it"]
        XCTAssertTrue(WordLearning.needsAsking(wrong: "there,", isKnown: { known.contains($0.lowercased()) }))
        XCTAssertFalse(WordLearning.needsAsking(wrong: "brix torp", isKnown: { known.contains($0.lowercased()) }))
        XCTAssertFalse(WordLearning.needsAsking(wrong: "", isKnown: { _ in true }))
    }

    func testPillSaysWhatWasLearned() {
        XCTAssertEqual(WordLearning.pillText(learned: "Brixtorp"), "Corrected — learned Brixtorp")
        XCTAssertEqual(WordLearning.pillText(learned: nil), "Corrected")
    }

    func testFixesCountOncePerDictationAndOldFilesRead() throws {
        let w = Word(text: "Brixtorp", heardAs: ["brix torp", "brixdorp"])
        let other = Word(text: "Quellmar", heardAs: ["kell mar"])
        XCTAssertEqual(Rules.fixes(in: "Brix torp and brixdorp, then Brixtorp.", words: [w, other]), [w.id])
        XCTAssertTrue(Rules.fixes(in: "Brixtorp is right already.", words: [w]).isEmpty)
        let old = #"{"id":"\#(UUID().uuidString)","text":"Örebro","heardAs":[],"changed":0,"removed":false}"#
        XCTAssertEqual(try JSONDecoder().decode(Word.self, from: Data(old.utf8)).fixed, 0)
    }
}

final class FixCountMergeTests: XCTestCase {
    func testMergeKeepsNewestSpellingAndHighestCount() {
        let id = UUID()
        let edited = Word(id: id, text: "Brixtorp", heardAs: ["brix torp"], changed: Date(timeIntervalSince1970: 200), fixed: 2)
        let counted = Word(id: id, text: "Brixtorp", heardAs: [], changed: Date(timeIntervalSince1970: 100), fixed: 7)
        let out = mergeWords([counted], [edited])
        XCTAssertEqual(out.first?.heardAs, ["brix torp"])
        XCTAssertEqual(out.first?.fixed, 7)
    }
}
