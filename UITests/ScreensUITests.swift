import XCTest

final class ScreensUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ part: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-sample", "-part:" + part]
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func testWordsScreen() {
        let app = launch("words")
        XCTAssertTrue(element(app, "wordsList").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "addWord").exists)
    }

    func testPhrasesScreen() {
        let app = launch("phrases")
        XCTAssertTrue(element(app, "phrasesList").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "addPhrase").exists)
    }

    func testTextsScreen() {
        let app = launch("texts")
        XCTAssertTrue(element(app, "textsList").waitForExistence(timeout: 10))
    }

    func testStylesScreen() throws {
        // Styles follow the app you dictate into, which only the Mac knows: the page is on the Mac only.
        #if os(macOS)
        let app = launch("styles")
        XCTAssertTrue(element(app, "stylesList").waitForExistence(timeout: 10))
        #else
        throw XCTSkip("The Styles page is on the Mac only.")
        #endif
    }

    /// 0.3: the small "Fix last dictation" window from the menu bar (Mac only): click a word, it becomes "Heard as".
    func testFixLastDictationWindow() throws {
        #if os(macOS)
        let app = XCUIApplication()
        app.launchArguments = ["-sample", "-open:fixLast"]
        app.launch()
        XCTAssertTrue(element(app, "fixLast.words").waitForExistence(timeout: 10))
        element(app, "fixLast.word.1").click()
        XCTAssertTrue(app.staticTexts["fixLast.heard"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(app.staticTexts["fixLast.heard"].label, "—")
        #else
        throw XCTSkip("The menu bar windows are on the Mac only.")
        #endif
    }

    func testAddWordShowsInList() {
        let app = launch("words")
        let add = element(app, "addWord")
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let field = app.textFields["wordEditor.word"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Testword")
        element(app, "wordEditor.save").tap()
        // The row is a button, so the word is its label, not a text of its own.
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Testword")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }
}
