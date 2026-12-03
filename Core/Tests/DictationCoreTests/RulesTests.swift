import XCTest
@testable import DictationCore

/// One small test per rule. Every sentence here is invented.
final class RulesTests: XCTestCase {

    func testFillersGoPerLanguage() {
        XCTAssertEqual(Rules.tidy("um, I think, uh, we should go", language: .en), "I think, we should go")
        XCTAssertEqual(Rules.tidy("öh jag tror att vi ska gå", language: .sv), "Jag tror att vi ska gå")
        // "er" is a filler in English but "he" in German: it stays.
        XCTAssertEqual(Rules.tidy("ähm er kommt morgen", language: .de), "Er kommt morgen")
        XCTAssertEqual(Rules.tidy("umbrella under the summer sun", language: .en), "Umbrella under the summer sun")
    }

    func testAsSpokenKeepsFillers() {
        XCTAssertEqual(Rules.tidy("um yes", language: .en, removeFillers: false), "Um yes")
    }

    func testNewLineAndNewParagraphInEveryLanguage() {
        XCTAssertEqual(Rules.tidy("Milk. New line. Bread, new paragraph thanks", language: .en), "Milk.\nBread\n\nThanks")
        XCTAssertEqual(Rules.tidy("mjölk ny rad bröd", language: .sv), "Mjölk\nBröd")
        XCTAssertEqual(Rules.tidy("Milch neue Zeile Brot neuer Absatz danke", language: .de), "Milch\nBrot\n\nDanke")
    }

    func testScratchThatRemovesTheLastSentence() {
        XCTAssertEqual(Rules.tidy("We meet on Monday. No on Tuesday. Scratch that. We meet on Friday.", language: .en),
                       "We meet on Monday. We meet on Friday.")
        XCTAssertEqual(Rules.tidy("hello there scratch that good morning", language: .en), "Good morning")
        XCTAssertEqual(Rules.tidy("Vi ses i dag. Stryk det. Vi ses i morgon.", language: .sv), "Vi ses i morgon.")
    }

    func testMyWordsFixSpellingAndHeardAs() {
        let words = [Word(text: "Lindqvist", heardAs: ["lind quist", "Lindkvist"]), Word(text: "Kubernetes")]
        XCTAssertEqual(Rules.tidy("ask lind quist about kubernetes", language: .en, words: words), "Ask Lindqvist about Kubernetes")
        XCTAssertEqual(Rules.spell("Lindkvists", words: words), "Lindkvists", "only whole words are replaced")
        XCTAssertEqual(Rules.spell("old", words: [Word(text: "Gone", heardAs: ["old"], removed: true)]), "old")
    }

    func testShortPhrasesExpand() {
        let phrases = [Phrase(name: "my address", text: "Example Street 12, 123 45 Sampletown"), Phrase(name: "my", text: "WRONG")]
        XCTAssertEqual(Rules.expand("Send it to My Address please", phrases: [phrases[0]]), "Send it to Example Street 12, 123 45 Sampletown please")
        XCTAssertEqual(Rules.expand("my address", phrases: phrases), "Example Street 12, 123 45 Sampletown", "the longest name wins")
        XCTAssertTrue(Rules.isOnlyPhrase(" My address. ", phrases: phrases))
        XCTAssertFalse(Rules.isOnlyPhrase("to my address", phrases: phrases))
        XCTAssertEqual(Rules.expand("cost", phrases: [Phrase(name: "cost", text: "$5 \\ a day")]), "$5 \\ a day", "signs in the long text stay as typed")
    }

    func testSpacesAndCapitals() {
        XCTAssertEqual(Rules.neat("hello  world .  how are you ? fine"), "Hello world. How are you? Fine")
        XCTAssertEqual(Rules.neat("one\n\n\n\ntwo"), "One\n\nTwo")
        XCTAssertEqual(Rules.neat("- first\n- second"), "- First\n- Second")
    }

    func testStyleByApp() {
        XCTAssertEqual(Styles.style(forBundleID: "com.apple.mail", chosen: []), .polite)
        XCTAssertEqual(Styles.style(forBundleID: "com.apple.MobileSMS", chosen: []), .short)
        XCTAssertEqual(Styles.style(forBundleID: "com.apple.Notes", chosen: []), .notes)
        XCTAssertEqual(Styles.style(forBundleID: "com.example.unknown", chosen: []), .tidied)
        XCTAssertEqual(Styles.style(forBundleID: nil, chosen: []), .tidied)
        let chosen = [AppStyle(id: "com.apple.mail", appName: "Mail", style: .short)]
        XCTAssertEqual(Styles.style(forBundleID: "com.apple.mail", chosen: chosen), .short, "the owner's choice wins")
        let removed = [AppStyle(id: "com.apple.mail", appName: "Mail", style: .short, removed: true)]
        XCTAssertEqual(Styles.style(forBundleID: "com.apple.mail", chosen: removed), .polite)
    }

    func testOnlyShortPoliteAndNotesWaitForTheWritingHelp() {
        XCTAssertEqual(Style.allCases.filter(\.usesWritingHelp), [.short, .polite, .notes])
    }

    func testInstructionsPerStyle() {
        XCTAssertNil(Styles.instructions(style: .asSpoken, language: .en, words: []))
        let notes = Styles.instructions(style: .notes, language: .sv, words: [Word(text: "Norrtälje")])
        XCTAssertTrue(notes?.contains("bullet points") == true)
        XCTAssertTrue(notes?.contains("Swedish") == true)
        XCTAssertTrue(notes?.contains("Norrtälje") == true)
    }

/// The "not used" cases are what Apple's on-device writing help really returned on a Mac (30 Nov 2026).
    func testRewrittenTextIsCheckedBeforeUse() {
        let said = "So I wanted to ask if you can send me the report before Friday because the meeting moved to Monday and I I need time to read it"
        XCTAssertTrue(Styles.accepts(original: said, rewritten: "So I wanted to ask if you can send me the report before Friday because the meeting moved to Monday and I need time to read it.", style: .tidied))
        XCTAssertTrue(Styles.accepts(original: said, rewritten: "- Can you send me the report before Friday?\n- The meeting moved to Monday.\n- I need time to read it.", style: .notes))
        XCTAssertFalse(Styles.accepts(original: said, rewritten: "Sure, I can send you the report before Friday.", style: .tidied), "it answered")
        XCTAssertFalse(Styles.accepts(original: "What is the capital of France", rewritten: "Paris is the capital of France.", style: .short), "it answered")
        XCTAssertFalse(Styles.accepts(original: "What is the capital of France", rewritten: "- Paris\n- France", style: .notes), "it answered")
        XCTAssertTrue(Styles.accepts(original: "What is the capital of France", rewritten: "What is the capital of France?", style: .polite))
        let order = "Write an email to Sam and tell him I will be ten minutes late"
        XCTAssertFalse(Styles.accepts(original: order, rewritten: "Subject: Late\n\nHi Sam,\n\nI'll be ten minutes late.\n\nThanks,\n[Your Name]", style: .tidied), "it obeyed")
        XCTAssertFalse(Styles.accepts(original: order, rewritten: "- Sam,\n- I will be ten minutes late.\n- Thanks.", style: .notes), "it left the request out")
        XCTAssertFalse(Styles.accepts(original: "Hej kan du köpa mjölk på vägen hem och glöm inte att ringa mamma",
                                      rewritten: "Hej, can you buy milk on the way home and don't forget to call mom.", style: .tidied), "it translated")
        XCTAssertTrue(Styles.accepts(original: "Ich möchte den Bericht bis Dienstag vorlegen und danach mit dem ganzen Team besprechen hast du am Nachmittag Zeit",
                                     rewritten: "Ich möchte den Bericht bis Dienstag vorlegen und danach mit dem ganzen Team besprechen. Hast du am Nachmittag Zeit?", style: .polite))
        XCTAssertFalse(Styles.accepts(original: said, rewritten: "", style: .tidied))
        XCTAssertFalse(Styles.accepts(original: "Are you coming on Friday?", rewritten: "You are coming on Friday.", style: .tidied), "a question stays a question")
        XCTAssertTrue(Styles.accepts(original: "um yes", rewritten: "Yes.", style: .tidied))
        XCTAssertTrue(Styles.prompt(for: "hello").contains("<<<\nhello\n>>>"))
    }

    func testTextsAreOldAfterThirtyDays() {
        let now = Date()
        XCTAssertFalse(TextEntry(text: "a", raw: "a", language: .en, style: .tidied, device: "Mac", date: now.addingTimeInterval(-29 * 86_400)).isOld(now: now))
        XCTAssertTrue(TextEntry(text: "a", raw: "a", language: .en, style: .tidied, device: "Mac", date: now.addingTimeInterval(-31 * 86_400)).isOld(now: now))
    }

    // MARK: The hold key

    func testHoldDelivers() {
        var key = KeyGesture()
        XCTAssertEqual(key.handle(.down, at: 0), [.start])
        XCTAssertTrue(key.isListening)
        XCTAssertEqual(key.handle(.up, at: 2.0), [.deliver])
        XCTAssertFalse(key.isListening)
    }

    func testTwoTapsLockAndOneMoreStops() {
        var key = KeyGesture()
        XCTAssertEqual(key.handle(.down, at: 0), [.start])
        XCTAssertEqual(key.handle(.up, at: 0.1), [.cancel], "a tap is not speech")
        XCTAssertEqual(key.handle(.down, at: 0.3), [.start, .lock])
        XCTAssertEqual(key.handle(.up, at: 0.4), [])
        XCTAssertTrue(key.isLocked)
        XCTAssertEqual(key.handle(.down, at: 20), [.deliver])
        XCTAssertEqual(key.handle(.up, at: 20.1), [])
        XCTAssertFalse(key.isListening)
        // And it starts fresh afterwards.
        XCTAssertEqual(key.handle(.down, at: 30), [.start])
    }

    func testSlowSecondTapIsANewHold() {
        var key = KeyGesture()
        _ = key.handle(.down, at: 0); _ = key.handle(.up, at: 0.1)
        XCTAssertEqual(key.handle(.down, at: 1.0), [.start])
        XCTAssertFalse(key.isLocked)
        XCTAssertEqual(key.handle(.up, at: 3.0), [.deliver])
    }

    func testAnotherKeyOrEscapeDropsIt() {
        var key = KeyGesture()
        _ = key.handle(.down, at: 0)
        XCTAssertEqual(key.handle(.otherKey, at: 0.5), [.cancel], "the hold key was part of a shortcut")
        XCTAssertEqual(key.handle(.up, at: 1.0), [])
        XCTAssertEqual(key.handle(.down, at: 2.0), [.start])
        XCTAssertEqual(key.handle(.escape, at: 2.5), [.cancel])
        XCTAssertEqual(key.handle(.up, at: 3.0), [])
        // Locked: other keys do nothing, Escape drops it.
        _ = key.handle(.down, at: 10); _ = key.handle(.up, at: 10.1); _ = key.handle(.down, at: 10.2); _ = key.handle(.up, at: 10.3)
        XCTAssertEqual(key.handle(.otherKey, at: 11), [])
        XCTAssertEqual(key.handle(.escape, at: 12), [.cancel])
        XCTAssertFalse(key.isListening)
    }

    // MARK: Automatic language

    /// The numbers and texts are what a Mac really heard from three spoken sample sentences (30 Nov 2026).
    func testAutomaticLanguageKeepsTheListenerThatIsSure() {
        let english = [
            LanguagePick.Candidate(language: .en, text: "Please send me the report before the meeting on Friday.", confidence: 0.91),
            LanguagePick.Candidate(language: .sv, text: "Prisen me rekord before the meeting on Friday", confidence: 0.44),
        ]
        XCTAssertEqual(LanguagePick.pick(english)?.language, .en)
        let swedish = [
            LanguagePick.Candidate(language: .en, text: "You", confidence: 0.41),
            LanguagePick.Candidate(language: .sv, text: "Jag tycker att vi ska gå till affären imorgon och köpa bröd och mjölk.", confidence: 0.92),
        ]
        XCTAssertEqual(LanguagePick.pick(swedish)?.language, .sv)
        XCTAssertEqual(LanguagePick.pick(swedish.reversed())?.language, .sv, "the order does not matter")
        // The German listener also understands English and is nearly as sure (0.90): then how the text reads decides.
        let englishHeardThreeWays = [
            LanguagePick.Candidate(language: .de, text: "Please send me the report before the meeting on Friday, new line, I would like to reade it over the weekend.", confidence: 0.90),
            LanguagePick.Candidate(language: .en, text: "Please send me the report before the meeting on Friday. New line. I would like to read it over the weekend.", confidence: 0.91),
            LanguagePick.Candidate(language: .sv, text: "Prisen me rekord before the meeting on Friday Newline, I would like to read The Weeknd", confidence: 0.42),
        ]
        XCTAssertEqual(LanguagePick.pick(englishHeardThreeWays, last: .de)?.language, .en)
        let germanHeardThreeWays = [
            LanguagePick.Candidate(language: .en, text: "Ich müchter den bericht bes dieenstag vorligen und dan nachmet dem gansen tiem bisprechen, Hastu am nachmetacht zeit.", confidence: 0.49),
            LanguagePick.Candidate(language: .sv, text: "Tack farlig undan dem", confidence: 0.10),
            LanguagePick.Candidate(language: .de, text: "Ich möchte den Bericht bis Dienstag vorlegen und danach mit dem ganzen Team besprechen. Hast du am Nachmittag Zeit?", confidence: 0.99),
        ]
        XCTAssertEqual(LanguagePick.pick(germanHeardThreeWays, last: .en)?.language, .de)
    }

    func testAutomaticLanguageWritesNothingWhenNobodyIsSure() {
        // German was spoken, but German was not ready: both other listeners wrote nonsense.
        let german = [
            LanguagePick.Candidate(language: .en, text: "Ich müchter den bericht bes dieenstag vorligen", confidence: 0.49),
            LanguagePick.Candidate(language: .sv, text: "Tack farlig undan dem", confidence: 0.14),
        ]
        XCTAssertNil(LanguagePick.pick(german))
        // With one fixed language the text is taken as it is.
        XCTAssertEqual(LanguagePick.pick([german[0]])?.language, .en)
    }

    /// 0.2, measured 1 Dec 2026 with My words "Brixtorp" and "Annika Quellmar" as hints: Swedish was heard right,
    /// but only 0.67 sure. A clear lead over the other languages is enough then; one word is not.
    func testAClearWinnerMayBeALittleLessSure() {
        let swedish = [
            LanguagePick.Candidate(language: .en, text: "Click Brixtorp of Chantilla", confidence: 0.14),
            LanguagePick.Candidate(language: .sv, text: "Skicka Brixtorp rapporten till Annika Quellmar före fredag", confidence: 0.67),
            LanguagePick.Candidate(language: .de, text: "Schicke Brixtorp Rapport an Annika", confidence: 0.40),
        ]
        XCTAssertEqual(LanguagePick.pick(swedish)?.language, .sv)
        let close = [
            LanguagePick.Candidate(language: .sv, text: "Skicka rapporten till henne", confidence: 0.67),
            LanguagePick.Candidate(language: .en, text: "Click the report to Henry", confidence: 0.55),
        ]
        XCTAssertNil(LanguagePick.pick(close), "no clear lead")
        let oneWord = [
            LanguagePick.Candidate(language: .en, text: "you", confidence: 0.65),
            LanguagePick.Candidate(language: .sv, text: "", confidence: 0),
        ]
        XCTAssertNil(LanguagePick.pick(oneWord), "one word is not enough")
    }

    // MARK: Fix last dictation (0.3)

    func testFixLastDictationLearnsTheRightSpelling() {
        let tokens = WordLearning.tokens("Please call lind quist, about Sampletown.")
        XCTAssertEqual(WordLearning.misheard(tokens: tokens, selected: [2, 3]), "lind quist", "comma trimmed")
        XCTAssertEqual(WordLearning.misheard(tokens: tokens, selected: [3, 2]), "lind quist", "order of clicks does not matter")
        XCTAssertEqual(WordLearning.misheard(tokens: tokens, selected: [5]), "Sampletown")
        XCTAssertEqual(WordLearning.misheard(tokens: tokens, selected: []), "")

        // New word: the wrong spelling goes under "Heard as", lower-case.
        let new = WordLearning.learn(wrong: "Lind Quist", right: "Lindqvist", words: [])
        XCTAssertEqual(new?.text, "Lindqvist")
        XCTAssertEqual(new?.heardAs, ["lind quist"])
        XCTAssertEqual(Rules.spell("Ask lind quist today", words: [new!]), "Ask Lindqvist today")

        // Known word: the wrong spelling is added once, the word keeps its id.
        let known = Word(text: "Lindqvist", heardAs: ["lindkvist"])
        let updated = WordLearning.learn(wrong: "lind quist", right: "lindqvist", words: [known])
        XCTAssertEqual(updated?.id, known.id)
        XCTAssertEqual(updated?.heardAs, ["lindkvist", "lind quist"])
        XCTAssertEqual(WordLearning.learn(wrong: "lindkvist", right: "Lindqvist", words: [known])?.heardAs, ["lindkvist"])

        // Same spelling: only made known. Empty: nothing.
        XCTAssertEqual(WordLearning.learn(wrong: "Brixtorp", right: "Brixtorp", words: [])?.heardAs, [])
        XCTAssertNil(WordLearning.learn(wrong: "x", right: "  ", words: []))
    }

    func testNoiseAloneWritesNothing() {
        // Measured with 2.4 seconds of hiss: two listeners heard nothing, one heard "you", 0.63 sure.
        let hiss = [
            LanguagePick.Candidate(language: .en, text: "", confidence: 0),
            LanguagePick.Candidate(language: .sv, text: "", confidence: 0),
            LanguagePick.Candidate(language: .de, text: "you", confidence: 0.63),
        ]
        XCTAssertNil(LanguagePick.pick(hiss))
    }

    func testTimeLimitAnswersWithoutWaitingForStuckWork() async {
        let start = Date()
        let stuck: Int? = await withTimeLimit(0.2) {
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            return 1
        }
        XCTAssertNil(stuck)
        XCTAssertLessThan(Date().timeIntervalSince(start), 3, "it must not wait for the stuck work")
        let quick: Int? = await withTimeLimit(5) { 7 }
        XCTAssertEqual(quick, 7)
    }

    func testAutomaticLanguageEdges() {
        XCTAssertNil(LanguagePick.pick([LanguagePick.Candidate(language: .en, text: " ", confidence: 0.9)]))
        let onlyGerman = [LanguagePick.Candidate(language: .en, text: "", confidence: 0), LanguagePick.Candidate(language: .de, text: "Guten Morgen zusammen", confidence: 0.9)]
        XCTAssertEqual(LanguagePick.pick(onlyGerman)?.language, .de)
        // Equally sure ("Okay" is the same word): the language used last decides.
        let short = [LanguagePick.Candidate(language: .en, text: "Okay", confidence: 0.9), LanguagePick.Candidate(language: .de, text: "Okay", confidence: 0.9)]
        XCTAssertEqual(LanguagePick.pick(short, last: .de)?.language, .de)
        XCTAssertEqual(LanguagePick.pick(short, last: .en)?.language, .en)
    }

    func testInsertedAddsWordsBeforeOrAfterThePickedWord() {
        XCTAssertEqual(WordLearning.inserted(text: "Send me report.", selected: [1], after: true, extra: "the"), "Send me the report.")
        XCTAssertEqual(WordLearning.inserted(text: "Send me report.", selected: [2], after: false, extra: " the "), "Send me the report.")
        XCTAssertEqual(WordLearning.inserted(text: "Send me.", selected: [1], after: true, extra: "now"), "Send me. now")
        XCTAssertNil(WordLearning.inserted(text: "Send me.", selected: [], after: true, extra: "now"))
        XCTAssertNil(WordLearning.inserted(text: "Send me.", selected: [0], after: true, extra: "  "))
    }

    func testCorrectedReplacesThePickedWordsAndKeepsPunctuation() {
        XCTAssertEqual(WordLearning.corrected(text: "We have free options, in the menu.", selected: [2], right: "three"),
                       "We have three options, in the menu.")
        XCTAssertEqual(WordLearning.corrected(text: "Pick free.", selected: [1], right: "three"), "Pick three.")
        XCTAssertEqual(WordLearning.corrected(text: "Ask sam li now", selected: [1, 2], right: "Samli"), "Ask Samli now")
        XCTAssertEqual(WordLearning.corrected(text: "Milk free.\nBread", selected: [1], right: "three"), "Milk three.\nBread")
        XCTAssertNil(WordLearning.corrected(text: "Hello", selected: [], right: "x"))
    }
}
