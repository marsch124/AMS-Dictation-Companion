import Foundation

// "How it works", "Signs in this app" and "What's new": every text lives here as DATA so a test can check it
// (one sentence per line, every sign listed once). The screens only draw it.
// The truth is the code: a line describes only what is really on a screen in this version.

public enum Guide {
    /// The version the app shows and the newest release below must carry.
    public static let appVersion = "0.16.5"
    public static let date = "8 December 2026"

    // MARK: - How it works

    /// One part of "How it works": one picture of the real screen (day and night) and a few one-sentence lines.
    /// The picture's asset names are `guide-<key>-light` and `guide-<key>-dark`; `picture` is nil until it is made.
    public struct Part: Identifiable, Sendable, Equatable {
        public let key: String
        public let title: String
        public let picture: String?
        public let lines: [String]
        public var id: String { key }
    }

    public static let parts: [Part] = [
        Part(key: "what", title: "What it is", picture: "guide-phone-dictate", lines: [
            "You speak, and tidy text comes out.",
            "Everything happens on your device, with Apple's own listening and Apple's on-device writing help.",
            "Your voice and your texts are never sent to the internet.",
            "The only download is the optional Whisper model on the Mac, fetched once.",
            "The voice recording is never kept.",
        ]),
        Part(key: "mac", title: "Dictate on the Mac", picture: "guide-mac-dictate", lines: [
            "Hold the hold key while you speak; let go and the text lands where the cursor is, in any app.",
            "The hold key starts as the Globe key; Settings can change it to Right Option, Right Command or Right Control.",
            "Tap the key twice to lock it on for a long text; tap once more to stop.",
            "Press Escape to cancel.",
            "It listens with the Mac's own microphone; in Settings › Microphone you can choose the one from the Mac's Sound settings instead.",
            "The app lives in the menu bar only, with no Dock icon.",
            "Its window opens from the menu: Open AMS Dictation Companion, or Texts, or Settings….",
            "Opening the app again from Alfred, Finder or Spotlight opens its window.",
            "The window never opens by itself, not even when a permission is missing; the pill tells you instead.",
            "Its mark in the menu bar is a small microphone with a D at its foot.",
            "If you cannot see it, it is hidden behind the camera notch or in a menu-bar tidying app.",
            "The menu under the microphone mark opens with a left or a right click.",
            "Its History lists your last 10 texts, newest first, with the time; a click types that text in again where your cursor is.",
            "History › All texts… opens the full list.",
            "The menu also lists Automatic, English, Svenska and Deutsch, with a tick by the chosen one.",
            "One click on a language switches it.",
        ]),
        Part(key: "pill", title: "The pill", picture: "guide-pill", lines: [
            "While you speak, a small dark pill shows at the bottom of the screen, a quarter of the way in from the left, out of the way of text fields.",
            "Settings › Pill see-through makes it see-through, from 0 % (solid) to 70 %.",
            "Drag the pill with the mouse to any place; it stays there next time.",
            "Settings › Dictating › Pill place has the button Put back, which returns it to the standard place.",
            "While you speak, two lines of live words show: the older line dim on top, the newest line bright below.",
            "New words roll in at the bottom line; the text is a quick preview and the finished text can differ.",
            "Before you say anything, the top line says Listening… and the bottom line shows the hint \"click or press: ⇧ style · ⌃ language\".",
            "Dictate again into the same app within a minute and a space is typed first, so texts never run together.",
            "On the left five thin coloured bars show the sound; on the right two small chips show the style (blue) and the language (purple: AUTO, EN, SV or DE).",
            "Tap Shift to change the style and Control to change the language, while you hold or when it is locked, or click a chip.",
            "Click the blue chip for the next style, or tap the purple chip to choose the language from a small menu: English · EN, Svenska · SV, Deutsch · DE.",
            "The chips answer a click all the time, also while you hold the key. Auto stays in Settings and the menu bar menu, and the Control key still cycles Auto, EN, SV, DE.",
            "The text is typed in where your cursor is; your clipboard is never touched.",
            "Only if the app may not type (Accessibility off), the text goes to the clipboard and the pill says \"Copied — press ⌘V\".",
            "After each dictation the pill stays 6 seconds with a green tick and \"Typed in\".",
            "Above it, the newest line you typed shows; tap a word there to fix it.",
            "Its back-arrow button (⌃⌥Z) Undo removes the text just typed, until you press any key; with the clipboard there is no Undo.",
            "Next to Undo is a pencil button with ⌃⌥Ä: Fix a word. Or tap a word in the text.",
            "If a permission is missing, the pill says so at the start, with an orange dot: \"… is not allowed\".",
            "Its button Allow opens the right page of System Settings.",
        ]),
        Part(key: "phone", title: "Dictate on iPhone and iPad", picture: "guide-phone-listening", lines: [
            "The page Dictate has a big round microphone button.",
            "Tap it to start and tap it again to stop.",
            "The text appears below, with Copy and Share.",
            "The microphone keyboard (next part) dictates inside other apps.",
        ]),
        Part(key: "keyboard", title: "Keyboard (iPhone and iPad)", picture: "guide-keyboard", lines: [
            "Turn it on once: Settings app › General › Keyboard › Keyboards › Add New Keyboard › AMS Dictation, then tap it and turn on Allow Full Access.",
            "In any app, tap the globe to switch to the AMS Dictation keyboard.",
            "Tap the big blue microphone, \"Tap to dictate\": AMS Dictation opens and listens at once, with a red Stop button.",
            "Tap Done, wait for \"Ready — go back\", then tap ◀ at the top left to return to the app you were in.",
            "The keyboard puts the text in by itself; a text waits at most 10 minutes.",
            "The style button steps through Tidied, Short, Polite, Notes and As spoken; the globe goes back to Apple's keyboard.",
        ]),
        Part(key: "languages", title: "Languages", picture: "guide-settings", lines: [
            "You can speak English, Svenska or Deutsch.",
            "Automatic listens in all three and keeps the one that fits.",
            "One dictation has one language.",
            "Mixing languages inside one sentence is not promised.",
            "On every device the listening learns your My words, in all three languages.",
            "Settings › Languages on this device shows a row My words: Learned, or No words yet.",
            "The app fetches Apple's language packs by itself at its first start; this can take a few minutes.",
        ]),
        Part(key: "styles", title: "Styles", picture: "guide-mac-styles", lines: [
            "Tidied keeps your own words, drops the \"um\" and adds commas and full stops.",
            "Short is for messages, Polite is for mail and Notes makes bullet points.",
            "As spoken keeps every word.",
            "Tidied is instant; Short, Polite and Notes take a few seconds, because Apple's writing help rewrites them.",
            "On the Mac the app you are in picks the style: Mail is Polite, Messages is Short, Notes is Notes, all others are Tidied.",
            "The page Styles lists the apps and lets you change each one.",
        ]),
        Part(key: "words", title: "My words and Short phrases", picture: "guide-words", lines: [
            "My words are names and special words that must be spelt right.",
            "Each word can have \"heard as\" spellings that are replaced by it.",
            "A short phrase is a short name that gives you a long text.",
            "Say \"my address\" and your whole address is written.",
            "A new or changed word counts from your next dictation on.",
            "On the Mac two quick ways wait in the menu bar menu: Add word… and Fix last dictation….",
        ]),
        Part(key: "fix", title: "Fix a word", picture: "guide-mac-fix", lines: [
            "Tap a word in the pill, or press the keys ⌃⌥Ä, for 6 seconds after a dictation. (Undo: ⌃⌥Z.)",
            "Or choose Fix last dictation… in the menu bar menu; it is grey until you have dictated something.",
            "A small window shows your last text, each word as a button.",
            "Click the word that went wrong; click its neighbour too when one word was written as two.",
            "Type the right spelling in the box Right spelling and press Save. The word in the text you just typed changes too, in the box you dictated into.",
            "Under the box the Mac's dictionary says In the dictionary, or Not in the dictionary with spellings to tap (Did you mean).",
            "The app adds it to My words, with the wrong one under Heard as, and fixes it from the next dictation on.",
            "The pill then says Saved to My words and the word, for 3 seconds.",
            "The window stays open for a second word: the picked words and the Right spelling box are cleared, a green line says Saved to My words with the words so far, and the heading says Saved. Click another word, or press Done.",
            "Before any save, Cancel (or Escape) closes the window; after a save the button is called Done.",
            "For a word that is not in the text, such as a name, pick nothing, type it in Right spelling and press Save: it is just added to My words.",
            "The text already written stays as it is; fix it there by hand once.",
            "Add word… in the same menu opens a small window for a new word without the big window.",
        ]),
        Part(key: "whisper", title: "Whisper (Mac, optional)", picture: "guide-mac-whisper", lines: [
            "Whisper is a stronger listener, better with accents and with Swedish and English mixed.",
            "Turn on Use Whisper in Settings › Whisper (Mac).",
            "The first time, the app downloads the Whisper model once, about 1.6 GB, with a progress bar and a Cancel button.",
            "Then it says Preparing… the first time only, which takes about 10 minutes.",
            "When it says Ready with a green tick, every dictation on the Mac is heard by Whisper.",
            "With Automatic, Whisper itself picks among English, Svenska and Deutsch.",
            "Your My words are handed to Whisper as a hint.",
            "If Whisper is not ready, fails or is too slow, Apple's listener is used and the text still comes.",
            "Remove Whisper frees the space and turns it off.",
            "iPhone and iPad always use Apple's listener.",
        ]),
        Part(key: "commands", title: "Spoken commands", picture: nil, lines: [
            "Say \"new line\", \"new paragraph\" or \"scratch that\".",
            "In Swedish say \"ny rad\", \"nytt stycke\" or \"stryk det\".",
            "In German say \"neue Zeile\", \"neuer Absatz\" or \"streich das\".",
        ]),
        Part(key: "texts", title: "Texts and privacy", picture: "guide-texts", lines: [
            "Texts lists everything you dictated, newest first.",
            "Texts are kept for 30 days and follow you to all your devices through iCloud.",
            "Copy puts a text on the clipboard again; Remove takes it out of the list.",
            "No voice recording is ever kept.",
            "On a first device an orange line says it is looking in iCloud; press Start without waiting.",
        ]),
    ]

    // MARK: - Signs in this app

    public struct Sign: Sendable, Equatable {
        public let mark: String
        public let meaning: String
    }

    /// The part "Signs in this app": every mark and colour that means something, once.
    public static let signs: [Sign] = [
        Sign(mark: "Microphone with a small D in the menu bar", meaning: "AMS Dictation Companion; click it for its menu."),
        Sign(mark: "Red microphone with a D in the menu bar", meaning: "The app is listening."),
        Sign(mark: "Pill with moving coloured bars", meaning: "The app is listening; the bars follow your voice."),
        Sign(mark: "Lock mark in the pill", meaning: "The key is locked on; tap it once more to stop."),
        Sign(mark: "Orange dot on a Settings row or in the pill", meaning: "Something is missing: a permission, a language pack, or Whisper did not start."),
        Sign(mark: "Back arrow with ⌃⌥Z in the pill", meaning: "Undo: removes the text just typed."),
        Sign(mark: "Pencil with ⌃⌥Ä in the pill", meaning: "Fix a word: opens Fix last dictation."),
        Sign(mark: "Two lines of words in the pill", meaning: "What the app hears right now; dim top line = older words, bright bottom line = the newest; a quick preview, the finished text can differ."),
        Sign(mark: "Blue chip in the pill", meaning: "The style (for example Polite); click it for the next style, also while you hold the key."),
        Sign(mark: "Purple chip in the pill", meaning: "The language (AUTO, EN, SV or DE); tap it to choose English, Svenska or Deutsch from a small menu, also while you hold the key."),
        Sign(mark: "Word in the Typed in pill", meaning: "Tap it to open Fix last dictation with that word picked."),
        Sign(mark: "Green tick in the pill", meaning: "The text is in."),
        Sign(mark: "Green tick on a Settings row", meaning: "Ready: the permission is given, the language or Whisper can listen."),
        Sign(mark: "EN, SV or DE on a text", meaning: "The language you dictated it in."),
        Sign(mark: "Tick by a language in the menu bar", meaning: "The language that is chosen now."),
        Sign(mark: "Word with a coloured background in Fix last dictation", meaning: "The words that were heard wrong."),
        Sign(mark: "Green tick under Right spelling", meaning: "The Mac's dictionary knows this spelling."),
        Sign(mark: "Orange mark under Right spelling", meaning: "The dictionary does not know it; check it or tap a suggestion."),
        Sign(mark: "Blue microphone on the keyboard", meaning: "Tap to dictate in AMS Dictation."),
        Sign(mark: "Green tick \"Ready — go back\"", meaning: "The text waits for the keyboard."),
        Sign(mark: "No sound — is the microphone muted?", meaning: "The recording was silent; check the microphone."),
    ]

    // MARK: - What's new

    public struct Release: Identifiable, Sendable, Equatable {
        public let version: String
        public let date: String
        public let items: [String]
        public var id: String { version }
    }

    /// Newest first.
    public static let news: [Release] = [
        Release(version: "0.16.5", date: "8 December 2026", items: [
            "Mac, bug you found: Save in Fix last dictation did not always change the text. Before: Save corrected the text you dictated only if you had pressed no key anywhere since the dictation; otherwise it only saved the word to My words and the text in your app stayed wrong, with no word about it. Now: Save looks for the dictated sentence in the box you are writing in (the Mac asks the app through Accessibility), selects it and types the corrected text over it. It works even after you typed elsewhere, clicked around or waited.",
            "Mac: if that box cannot be read, Save falls back to the old way: it deletes the letters it typed and types the text again, only when nothing was typed since.",
            "Mac: if the text cannot be found, the pill now says \u{201C}Word saved. Your text was not found \u{2014} change it by hand\u{201D}. Before, it stayed silent. The word is still saved to My words.",
            "Mac: after a successful fix the pill says \u{201C}Corrected\u{201D} (before: \u{201C}Typed in\u{201D}); when Save added words at the end of the text it says \u{201C}Added\u{201D}.",
            "Mac: the hint lines in the Fix window now say \u{201C}the box you dictated into\u{201D} (before: \u{201C}keep your cursor where it is\u{201D}).",
            "How it works: the part Fix a word now says Save corrects the text in the box you dictated into. Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.16.4", date: "8 December 2026", items: [
            "New: How it works starts with a line, \u{201C}Course: learn it with a practice screen\u{201D}, that opens this app\u{2019}s course in the browser \u{2014} a practice screen where you try every part without touching your own dictations. On Mac, iPhone and iPad.",
            "Behind the scenes: the pill\u{2019}s keys are marked so a weekly check of your apps can spot two apps using the same key. Nothing you see or press changes.",
        ]),
        Release(version: "0.16.3", date: "7 December 2026", items: [
            "Mac, bug you found: pressing ⌃⌥F in the pill after a dictation did two things at once. Cause: ⌃⌥F was \"Fix a word\" here and also \"Capture full screen\" in your other app AMS Hand Over, so one press opened Fix and took a picture of the screen. Before: Fix a word = ⌃⌥F. Now: Fix a word = ⌃⌥Ä, the key to the right of Ö on the Swedish keyboard (on a British keyboard, the same key is the apostrophe key).",
            "Undo is still ⌃⌥Z. Hand Over keeps ⌃⌥F for Capture full screen. Tapping a word in the pill still opens Fix, and the keys still work only while the pill shows after a dictation (6 seconds).",
            "The pencil button in the pill now shows ⌃⌥Ä; How it works and Signs in this app say the same.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.16.2", date: "7 December 2026", items: [
            "Mac, fixed — your Mac froze completely and had to be restarted. Cause: while you dictated, the app redrew its menu-bar microphone and the pill 20 times a second (to follow how loud you speak). macOS 26 passes every menu-bar redraw through Control Center, so each dictation sent it 250 to 500 updates a minute, until the Mac stopped answering.",
            "Now the menu-bar microphone is redrawn only when it really changes (grey to red and back): 2 times per dictation instead of hundreds. The pill's sound bars move at most 8 times a second (was 20), and its window is moved only when its size or place really changes.",
            "Also fixed: after each dictation, iCloud's progress reports made the app ask iCloud for the file again and read it twice — on every report. Now it reads at most once a second and asks iCloud only when the file is not up to date.",
            "Nothing you see changes: same pill, same sound bars, same menu.",
            "iPhone and iPad: the red ring around the Stop button follows your voice as before; only it redraws now, not the whole page.",
        ]),
        Release(version: "0.16.1", date: "4 December 2026", items: [
            "Mac, your two asks about the pill after a dictation. Padding: the text area was always 230 points wide, so a short text left a wide empty gap before the Undo and Fix buttons. Now the pill is only as wide as the text (up to 230 points, as before for long texts).",
            "Colour: the pill was very black (11 % white); it is now a softer dark grey (20 % white). The see-through slider in Settings still works on top of it.",
            "Checked, nothing changed: the \"Start when the Mac starts\" switch in Settings is registered with macOS and shows under Login Items.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.16", date: "3 December 2026", items: [
            "Mac, your question: a word is missing between two words. In Fix last dictation, click the word next to the gap, then choose \"Add before it\" or \"Add after it\" (the choice appears under the words once a word is picked; the standard is still \"Change it\"). Type the missing word and press Enter: it is put into the text you typed, with a space on each side. Before: you could only change a word, or add words at the very end. Now: also right before or after any word.",
            "Adding next to a word changes your typed text only; it is not added to My words. It works as long as you typed nothing else after the dictation; otherwise Save stays grey.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.15.5", date: "3 December 2026", items: [
            "Mac, your idea: in Fix last dictation, when you pick no word and type something in the field, Enter (or Save) now adds what you typed to the end of the text you just dictated, with a space in between. Before: a word typed with nothing picked was only added to My words. Now: it is typed into your text instead; it is not added to My words (use Add word… in the menu for that). The grey line under the field says which of the two Enter will do.",
            "It works as long as you typed nothing else after the dictation. Otherwise Enter only adds the word to My words, as before.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.15.4", date: "3 December 2026", items: [
            "Mac, bug you found: in Fix last dictation, Enter (or Save) saved the word to My words but did not change the word in the text you had typed. Cause: opening Fix with the keys ⌃⌥F counted as \"you typed on\", so the app gave up on mending the text. Before: Save never changed the typed text after ⌃⌥F. Now: the pill's keys ⌃⌥F and ⌃⌥Z no longer count, so Save (and Enter) replaces the word in the text you typed, as long as you have not typed anything else after the dictation.",
            "Fix last dictation now says it plainly when the typed text cannot be changed any more (you typed on, or dictated again): \"The text you typed stays as it is …\". Before, it only silently saved to My words.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.15.3", date: "3 December 2026", items: [
            "Mac, bug you found: sometimes \"Writing…\" stayed very long, although you had seen your words in the pill. Cause: my fix in 0.15.2 waited for the second listening for up to 10 seconds plus the length of your speech before using the pill's words. Before: up to 10 s + length. Now: when the pill already showed words, the app waits at most 2.5 s (plus a third of the length) and then types the pill's words. When the pill showed nothing, the long wait stays, so a quiet recording is still given its chance.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.15.2", date: "3 December 2026", items: [
            "Mac, bug you found: the pill showed your words while you spoke, but after you let go the app said \"Nothing heard\" (twice in a row). Before: the text came only from a second listening to the saved recording, and when that second listening came back empty, the words you had seen were thrown away. Now: if the second listening gives nothing or is not sure, the app types the words you saw in the pill. \"Nothing heard\" now only appears when the pill showed no words either.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.15.1", date: "3 December 2026", items: [
            "Mac, your ask: quieter buttons in the pill. Before (0.15): Undo and Fix were white filled capsules with black writing. Now: smaller writing, no fill, only a thin white frame on each, so they are less intrusive. Their icons and keys (⌃⌥Z, ⌃⌥F) are the same.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.15", date: "3 December 2026", items: [
            "Mac, your ask: the pill after a dictation shows everything again. Before (0.14): one line of words, a green tick with \"Typed in\", and only Undo with its keys ⌃⌥Z; the text was easy to cut off and the Fix keys ⌃⌥F were not shown. Now: the same two lines of text as while you speak (older line dim above, newest line below, words still tappable to fix), the green tick on the left, and two small buttons on the right with only an icon and their keys: the back arrow ⌃⌥Z for Undo, the pencil ⌃⌥F for Fix a word.",
            "Mac, bug you found: the blue style chip and the purple language chip did nothing while you were dictating. Before: they answered only when dictation was locked on (Globe twice). Now: they answer all the time, also while you hold the key. Click the blue chip for the next style, click the purple chip for a menu with EN, SV, DE. The keys ⇧ (style) and ⌃ (language) still work. The hint in the pill now says \"click or press: ⇧ style · ⌃ language\".",
            "How it works: the parts The pill and Fix a word describe the two icon buttons and the chips; Signs lists the pencil and the back arrow.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.14", date: "3 December 2026", items: [
            "Mac, your ask: a much smaller pill. Before: after a dictation the pill showed the words, a green tick with \"Typed in\", the button Undo and a wide button Fix a word with its keys ⌃⌥F. Now: the Fix a word button is gone, so that line is about one third narrower. Fixing a word still works: tap a word in the top row, or press ⌃⌥F.",
            "Mac, bug you found: Save in the Fix window did not change the word in the text. Before: Save only put the right spelling into My words, so \"free\" stayed \"free\" in what you had typed. Now: with a word picked, Save also corrects the text you typed: the window closes, the app goes back to your app, deletes the letters it typed and types the corrected text again. The pill shows \"Typed in\" again for 6 seconds, so you can fix a next word. It works only while you have not typed or clicked elsewhere since the dictation (keep your cursor where it is); otherwise Save only adds the word to My words, as before. The spelling check under Right spelling is unchanged.",
            "Mac, removed again because it was too complicated: the number keys on the pill words, the redo key ⌃⌥ Space, the slim pill while holding, and Settings › Pill shortcuts. They were only in test builds 0.13 and 0.13.1. The pill is as it was this morning, without the Fix a word button.",
            "How it works: the parts The pill and Fix a word no longer mention the button, and Fix a word says that Save changes the typed text.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.12", date: "2 December 2026", items: [
            "Mac, your ask: choose the language from a menu. Before (0.11): a tap on the purple language chip in the pill went to the next language, one at a time. Now: it opens a small pop-up menu with exactly three languages: English · EN, Svenska · SV, Deutsch · DE. Hovering the chip says \"Choose the language\".",
            "Auto is not in that menu. It is still in Settings and in the menu bar menu, and the Control key still cycles Auto, EN, SV, DE. The chip still answers only when dictation is locked on (Globe twice). The blue style chip still goes to the next style on a tap.",
            "Mac, your ask: Fix last dictation stays open for a second word. Before: Save closed the window. Now: after Save the picked words and the Right spelling box are cleared, a green line says \"Saved to My words:\" and the words so far, the heading says \"Saved. Click another word, or press Done.\", and the Cancel button is called Done.",
            "Cancel (before any save) and Escape still close the window. Each Save still shows the \"Saved to My words\" note in the pill.",
            "How it works: the part The pill describes the language menu; the part Fix a word describes the window staying open and Done. Signs: the purple chip sign now says it opens a language menu.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.11", date: "2 December 2026", items: [
            "Mac, your ask: tap a chip. Before: the style and the language could only be changed with the keys Shift and Control. Now: when you have locked dictation on (Globe twice), tap the blue style chip (Polite) for the next style, the purple language chip (EN) for the next language, same as the keys.",
            "While you hold the key (not locked) the chips do nothing, because you cannot click while holding. Hovering a chip says \"Change the style\" or \"Change the language\".",
            "Locked and before any words, the bottom line now says \"tap a chip: style · language\". Before: \"⇧ style · ⌃ language\".",
            "Mac, your ask: tap a word to fix it. Before: after a dictation you pressed Fix a word, then picked the wrong word in the window. Now: for 6 seconds after a dictation the pill has a top row with the newest line of what was typed; every word is a tap target, and a tap opens Fix last dictation with that word already picked.",
            "The Typed in pill is now two rows with 14 pt corners, like the listening pill. Undo and Fix a word are unchanged.",
            "How it works: the part The pill describes the chips and the tappable words. Signs: the blue and purple chip signs say tap, only when locked; new \"Word in the Typed in pill\".",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.10", date: "2 December 2026", items: [
            "Mac, your ask: two lines of live words in the pill. Before: one line with the language and the style in front (\"EN Polite\") and the last 7 words after them. Now: exactly two lines of live words; the older line is dim on top, the newest line is bright below, and new words roll in at the bottom.",
            "The language and the style moved out of the text line into two small chips stacked on the right: the style on top in blue (for example Polite), the language below in purple (for example EN). The old \"EN Polite words…\" row is gone.",
            "The pill is now: five thin coloured sound bars on the left, then the two lines of words (a fixed width, so it does not jitter), then the two chips.",
            "Before you say anything: the top line says \"Listening…\" (dim) and the bottom line shows the grey hint \"⇧ style · ⌃ language\".",
            "The other pill states are unchanged: Writing…, Typed in with Undo and Fix a word, and the missing-permission note.",
            "How it works: the part The pill describes the two lines and the chips. Signs: \"Grey words in the pill\" is now \"Two lines of words in the pill\", plus new \"Blue chip in the pill\" (the style) and \"Purple chip in the pill\" (the language).",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.9", date: "2 December 2026", items: [
            "Mac, your question \"isn't Add a word the same as Save?\": yes, so the blue + Add a word pill is gone from Fix last dictation (0.8 had it). Before: Save only worked when you had picked a wrong word. Now: Save also works with no word picked, when you have typed a spelling in Right spelling; the word is added to My words with nothing under Heard as.",
            "\"Heard as\" says \"nothing picked: a new word\" until you pick a word. The window also opens when nothing has been dictated yet, so a word can be added from it.",
            "Add word… in the menu bar menu is still there, for the full editor (several Heard as spellings).",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.8", date: "2 December 2026", items: [
            "Mac, your ask: keys for the pill. Before: during the 6 seconds after a dictation you had to move the mouse to Undo or Fix a word. Now: press Control + Option + Z for Undo, Control + Option + F for Fix a word. The keys are written on the two buttons. They work only while the buttons show.",
            "Mac, your ask: the Add a word button is a pill with an explanation. Before: a small orange text at the top right with no explanation. Now: a blue pill \"+ Add a word\" at the top left with the line \"For a word that is not in this text, such as a name: it goes straight into My words.\"",
            "Mac, your ask: no double title. Before: \"Fix last dictation\" stood twice, in the window's title bar and again inside it. Now: only in the title bar.",
            "Mac, your ask: more colour in Fix last dictation. Before: every word grey, small labels grey. Now: each word has its own light colour (blue, purple, pink, green, indigo in turn); a picked word is still orange. \"Heard as\" is purple, \"Right spelling\" is green with a green frame.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.7", date: "2 December 2026", items: [
            "Mac, your ask: the pill confirms a saved word. Before: after Save in Fix last dictation or Add word the window just closed, and you could not tell it had worked. Now: the pill shows \"Saved to My words: <word>\" for 3 seconds.",
            "Mac, your ask: an Add a word button inside Fix last dictation. Before: a word that was not in the dictation needed the menu bar menu (Add word…). Now: a small button + Add a word sits at the top right of the Fix window (also when nothing is dictated yet). It swaps the Fix window for the Add word window.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.6", date: "2 December 2026", items: [
            "Mac, your ask: a dictionary in Fix last dictation. Before: you typed the right spelling and had no way to check it (\"methology\" was accepted as typed). Now: under Right spelling the Mac's own dictionary checks it as you type.",
            "A word it knows shows a green tick and \"In the dictionary\". A word it does not know shows an orange mark, \"Not in the dictionary — check the spelling\", and up to 4 spellings under Did you mean; tap one and it replaces your text.",
            "The dictionary follows the language of the dictation (English, Swedish or German). With several words, each is checked.",
            "A name the dictionary does not know (like a surname) can still be saved; the check only advises.",
            "Signs: new \"Green tick under Right spelling\" and \"Orange mark under Right spelling\".",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.5", date: "2 December 2026", items: [
            "Mac, your ask: a space between dictations. Before: dictating again into the same app ran the texts together (\"…nowOkay\"). Now: when you dictate again into the same app within a minute, a space is typed first. Not when the new text starts with . , ; : ! ? ) … » \" ' or ’.",
            "Mac, your ask: Undo in the pill. Before: after a dictation the pill showed \"Typed in\" and the button Fix a word only. Now: it shows \"Typed in\", then two buttons, Undo and Fix a word.",
            "Undo removes the text just typed, including its leading space. It is offered only until you press any key or click elsewhere; after that the button goes away.",
            "The text stays in History after an Undo. When the text went to the clipboard (Accessibility off), there is no Undo.",
            "Mac, your ask: drag the pill. Before: it always sat at the bottom, a quarter in from the left. Now: drag it with the mouse to any place; it stays there next time.",
            "New in Settings › Dictating: Pill place, with the button Put back. It returns the pill to the standard place (bottom, a quarter in from the left, 14 points up).",
            "The pill now takes clicks where it is drawn, and it is only as big as itself. Before: it let all clicks through to the app below, except while it showed a button.",
            "Mac, your ask: live words. Before: while you spoke, the pill showed only the sound, the language and the style. Now: it also shows the last 7 words it hears, in grey (with \"…\" in front when there were more).",
            "These words are a quick preview from Apple's listener in the chosen language (Automatic: the language used last). The finished text can differ, because the full listening, and Whisper when it is on, runs after you let go.",
            "How it works: the part The pill has the lines for live words, Undo, dragging with Put back, and the space between dictations.",
            "Signs: new \"Undo in the pill\" (removes the text just typed) and \"Grey words in the pill\" (what the app hears right now, a preview).",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.4.7", date: "1 December 2026", items: [
            "Mac, your ask: the pill sits 10 points higher. Before: 4 points above the bottom of the screen (or the Dock). Now: 14 points.",
            "Nothing else changes.",
        ]),
        Release(version: "0.4.6", date: "1 December 2026", items: [
            "Mac, your ask: the pill moved halfway back. Before (0.4.5): in the bottom-left corner, over the sidebar. Now: its middle sits a quarter of the screen in from the left, still at the bottom.",
            "Nothing else changes.",
        ]),
        Release(version: "0.4.5", date: "1 December 2026", items: [
            "Mac, your asks for the pill: it now sits at the bottom LEFT of the screen. Before: in the middle, often over the text field you were writing in.",
            "The pill is slimmer: almost no space inside it (height 26 instead of 36 points, edges 8 instead of 16).",
            "Nothing in the pill is bold any more — the language, the style, \"Writing…\", \"Typed in\" and its buttons are all in plain letters.",
            "The voice bars are thin and coloured (blue, purple, pink, orange, yellow) instead of thick and white.",
            "New in Settings › Dictating: Pill see-through, a slider from 0 % (solid) to 70 %. It starts at 15 %, so the text below shows through a little.",
            "Signs in this app: \"Pill with moving coloured bars\".",
        ]),
        Release(version: "0.4.4", date: "1 December 2026", items: [
            "Mac, your ask: the D in the menu-bar mark is no longer bold and sits one step further right, clear of the microphone's foot. Before: a heavy D touching the microphone. Now: a thin D with a small gap.",
            "Nothing else changes.",
        ]),
        Release(version: "0.4.3", date: "1 December 2026", items: [
            "Mac, your ask: History in the menu-bar menu. Right-click (or click) the microphone with the D › History: your last 10 texts, newest first, each with its time (today) or its day (earlier) and its first words.",
            "Click a text there and it is typed in again where your cursor is — your clipboard stays untouched.",
            "History › All texts… opens the Texts page with every text of the last 30 days.",
            "Before: your texts were only on the Texts page of the big window.",
            "Mac: 0.4.2 (your clipboard is never touched) reaches the Mac with this version too.",
        ]),
        Release(version: "0.4.2", date: "1 December 2026", items: [
            "Mac: your clipboard is no longer touched. Before: the app put the text on the clipboard, pressed ⌘V for you, and a second later put back only plain text — a copied picture, file or formatted text was lost, and the dictation landed in your clipboard history. Now: the text is typed straight in where your cursor is; whatever you had copied stays as it was.",
            "Line breaks (for example in Notes style) are typed as Shift-Return, so a chat app makes a new line instead of sending the message.",
            "The pill now says \"Typed in\" instead of \"Pasted\".",
            "Only when the app may not type (Accessibility is off) does the text go to the clipboard, as before, and the pill says \"Copied — press ⌘V\".",
            "Copy on the Dictate page and in Texts still copies, because you ask for it.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.4.1", date: "1 December 2026", items: [
            "Mac: a new menu-bar mark, your pick 6 — a small microphone with a D at its foot. Before: a plain microphone, easy to mix up with AMS Mic Check's. Now: the D says it is Dictation; it is as small as your other menu-bar icons and turns red while it listens.",
            "Mac: on your Mac the mark had been placed behind the camera notch, so you could never see it. It now sits in your always-shown group, between the three dots and the headphones.",
            "How it works and Signs in this app: the menu-bar mark is described with its D; the red mark now reads \"Red microphone with a D\".",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.4", date: "1 December 2026", items: [
            "NEW on iPhone and iPad: the microphone keyboard \"AMS Dictation\". Before: you could dictate only inside the app and copy the text across; the keyboard was \"later\". Now: it types your dictation into any app.",
            "Turn it on once: Settings app › General › Keyboard › Keyboards › Add New Keyboard › AMS Dictation, then tap it and turn on Allow Full Access. Full Access is needed so the keyboard can pick up the text the app wrote; nothing leaves the device. In any app, tap the globe to switch to it.",
            "The keyboard has a big blue microphone button \"Tap to dictate\", a style button (tap to step through Tidied, Short, Polite, Notes, As spoken), delete, space, return, and the globe (back to Apple's keyboard).",
            "Tapping the microphone opens AMS Dictation, which starts listening at once: a full page with \"Listening…\", a big red Stop button and Cancel. Apple does not let a keyboard use the microphone itself, so this short trip into the app is needed.",
            "Tap Done and the text is made. The page then says \"Ready — go back\", shows the text and \"Tap ◀ at the top left to go back\". Since iOS 26.4 the trip back is one tap at the top left.",
            "Back in the first app, the keyboard puts the text in by itself. A text waits at most 10 minutes; after that it is dropped.",
            "If Allow Full Access is off, the keyboard says \"Turn on Allow Full Access\" and shows the steps.",
            "Fixed on the Mac: the big window opened by itself at the start again in 0.3.2. Cause: macOS reopened windows that were open when the app last quit. Now: the app never lets macOS restore its window; it opens only from the menu-bar menu, or when you open the app again from Alfred, Finder or Spotlight.",
            "How it works: new part \"Keyboard (iPhone and iPad)\"; the part Dictate on iPhone and iPad no longer says the keyboard comes later.",
            "Signs: new \"Blue microphone on the keyboard\" (tap to dictate in AMS Dictation) and \"Green tick Ready — go back\" (the text waits for the keyboard).",
            "Mac: nothing else changes.",
        ]),
        Release(version: "0.3.2", date: "1 December 2026", items: [
            "Mac: the big window never opens by itself any more. Before (0.3): it opened at the start whenever macOS reported a missing permission. Now: it opens only from the menu-bar menu, or when you open the app again from Alfred, Finder or Spotlight.",
            "Mac: a missing permission is now said by the pill at the bottom of the screen. About 2 seconds after the app starts it shows, for 12 seconds, an orange dot, \"Input Monitoring is not allowed\" (or Microphone, or Accessibility) and a button Allow. Allow opens the right page of System Settings.",
            "Mac: after every dictation the pill now stays 5 seconds with a green tick and \"Pasted\" (or \"Copied — press ⌘V\"), and a button Fix a word. Before: the pill disappeared at once, and Fix last dictation was only in the menu-bar menu, whose microphone can be hidden behind the camera notch when the menu bar is full (that happened on your Mac).",
            "Fix a word opens the small Fix last dictation window, the same as the menu item.",
            "The pill lets your clicks through to the app below, except while it shows a button.",
            "Add word… and Fix last dictation… in the menu-bar menu work as before. The small windows now close back to the app you were writing in, so the keyboard returns there.",
            "How it works: the part The pill has the lines for Fix a word and for \"… is not allowed\" with Allow; the part \"Fix a word from the menu bar\" is now called Fix a word and says it opens from the pill too; the Mac part no longer says the window opens by itself.",
            "Signs: new \"Green tick in the pill\" (the text is in); the orange dot sign now covers the pill too.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.3.1", date: "1 December 2026", items: [
            "Mac: opening the app again — from Alfred, Finder or Spotlight — now opens its window. Before: nothing happened when the app was already running, and with its menu-bar microphone hidden (behind the camera notch or in a menu-bar tidying app) there was no way in.",
            "Where the menu-bar microphone is: macOS shows menu-bar icons only to the right of the camera notch; when that space is full, the microphone is hidden. A menu-bar tidying app can show it, and you can move it into the always-shown part.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.3", date: "1 December 2026", items: [
            "Mac: the app now lives in the menu bar only. Before: it had a Dock icon and opened its big window at every start. Now: no Dock icon, and the window stays closed until you ask for it.",
            "Everything starts from the microphone mark in the menu bar. Its menu has Open AMS Dictation Companion, Texts and Settings… as before; the window still opens from there, for My words, Texts, Styles and Settings.",
            "One exception: at the very first start, while a permission is still missing, the window opens by itself so you can give the permissions.",
            "New in the menu bar menu: Add word…. It opens a small window that floats above the app you are in, with Word and Heard as (optional), and Cancel and Save. Escape is Cancel and Return is Save. You no longer have to open the big window to add a word.",
            "New in the menu bar menu: Fix last dictation…. It opens a small floating window that shows the text you dictated last, each word as a button.",
            "Click the word that went wrong. When one word was written as two (for example \"lind quist\"), click the neighbouring word too. The box Right spelling fills with what you clicked; type the right spelling and press Save.",
            "The app then adds the right spelling to My words, with the wrong one under Heard as. When that word is already in My words, it adds the wrong one to that word's Heard as instead. From your next dictation on, the mistake is corrected.",
            "The text already written stays as it is; fix it there by hand once.",
            "Fix last dictation… is grey until something has been dictated. If nothing has been dictated yet, the window says \"Nothing dictated yet.\"",
            "Signs: a word with a coloured background in Fix last dictation is a word that was heard wrong; it is listed in Signs in this app.",
            "How it works: the Mac part now says the app lives in the menu bar only; My words tells about the two quick ways; a new part \"Fix a word from the menu bar\" has its own picture.",
            "Nothing changes on iPhone and iPad.",
        ]),
        Release(version: "0.2.1", date: "1 December 2026", items: [
            "On the Mac, the app's file is now called \"AMS Dictation Companion\" with spaces, like your other apps, so Finder, Alfred and Spotlight show it that way. Before: \"AMSDictationCompanion\".",
            "Nothing else changes: your words, settings and the name on the iPhone stay the same.",
        ]),
        Release(version: "0.2", date: "1 December 2026", items: [
            "New: Learn My words, on every device. Apple's listening now learns your My words list, in English, Svenska and Deutsch.",
            "Tried on a Mac with two invented names: before, it wrote \"Brito\" and \"Anika Wilma\"; now it writes \"Brixtorp\" and \"Annika Quellmar\".",
            "Before: English and German used a newer listener that ignored My words, and only Swedish used the dictation listener. Now: all three languages listen with Apple's dictation listener, so My words help everywhere.",
            "English and German fetch Apple's dictation pack by themselves at the first start; until it is there, they listen as before.",
            "A new or changed word counts from your next dictation on; nothing has to be rebuilt.",
            "Automatic is a little less strict when one language is clearly ahead: a Swedish sentence with two unusual names was understood but refused before.",
            "\"Heard as\" spellings still apply afterwards.",
            "Settings › Languages on this device has a new row My words; it reads \"Learned (N words)\" or \"No words yet\", and names a language still waiting for its update.",
            "The My words page has a new note: \"The listening learns these words from your next dictation on.\"",
            "New on the Mac, optional: Whisper, a stronger listener, better with accents and with Swedish and English mixed.",
            "Tried on a Mac: Whisper wrote every test sentence right in English, Svenska and Deutsch, names included, in about 1 second each; Apple's listening missed a Swedish sentence played through the speakers that Whisper got right.",
            "It is free: Whisper runs on your Mac, with no account and no fees.",
            "Settings has a new section Whisper (Mac) with a switch Use Whisper.",
            "The first time you turn it on, the app downloads the Whisper model once, about 1.6 GB, with a progress bar (\"Downloading… 42 %\") and a Cancel button; then \"Preparing…\" the first time only, which takes about 10 minutes; then \"Ready\" with a green tick.",
            "The button Remove Whisper frees the space and turns it off.",
            "If the download fails, it says \"Could not download\" with a button Try again.",
            "When Whisper is on, every dictation on the Mac is heard by Whisper; with Automatic, Whisper itself picks among English, Svenska and Deutsch.",
            "Your My words are handed to Whisper as a hint.",
            "If Whisper is not ready, fails or is slower than its time limit, Apple's listener is used instead, so the text still comes.",
            "iPhone and iPad always use Apple's listener.",
            "Privacy: the Whisper model is fetched once from the internet (Hugging Face, public Whisper models from argmax, MIT licence); what you say is never sent anywhere, and without Whisper nothing is downloaded.",
            "New on the Mac: the menu under the microphone mark in the menu bar now lists Automatic, English, Svenska and Deutsch directly, with a tick by the chosen one. Before: a sub-menu Language. Now: one click.",
            "The key Control in the pill and the picker in Settings still work.",
            "Fixed: the guide's list of signs now has \"No sound — is the microphone muted?\" in the written specification too.",
            "Fixed: the line about a keyboard for other apps no longer says it comes in 0.2; the iPhone and iPad keyboard comes later.",
        ]),
        Release(version: "0.1.5", date: "1 December 2026", items: [
            "Mac: the app now listens with the Mac's own microphone. Before: it used the microphone from the Mac's Sound settings, such as your AirPods Max, which need about 3 seconds to switch on, so the first words were lost. Now: nothing is lost.",
            "New Settings row Microphone: \"The Mac's own microphone\" (the default) or \"As in the Mac's Sound settings\". A line under it says which microphone is in use now.",
            "When a recording has no sound at all, the app now says \"No sound — is the microphone muted?\". Before: it said nothing.",
            "Faster: the style Tidied is now instant, about 1 to 2 seconds from letting go to the text. Before: it waited 4 to 10 seconds for Apple's writing help. Short, Polite and Notes still use the writing help and take a few seconds. The Tidied line in the style list now ends with \"Instant.\".",
            "Small fix: a second key press while the text is being written can no longer finish the same recording twice.",
        ]),
        Release(version: "0.1.4", date: "1 December 2026", items: [
            "Fixed: the orange line “Looking for your words and texts in iCloud…” came back at every start, so you had to press Start without waiting each time.",
            "Now the app remembers your answer on this device: the line shows once and not again.",
            "Texts from another device are still picked up when they arrive later; nothing is overwritten.",
        ]),
        Release(version: "0.1.3", date: "1 December 2026", items: [
            "Fixed: after a dictation the Mac pill kept saying \"Writing…\" and, on the Dictate page, the button kept turning. Before: it never stopped. Now: the text appears, or the app says \"Nothing heard\".",
            "The cause: when a recording is empty, Apple's listener waits without end. Now a recording shorter than a third of a second is skipped and the app says \"Nothing heard\".",
            "New safety: every step has a time limit. When the time is up, the app goes on with what it has, or says \"Nothing heard\". It can no longer get stuck.",
            "Automatic language: noise alone no longer becomes a word. The app now writes nothing unless the best listener is quite sure. Before it was a little less strict.",
        ]),
        Release(version: "0.1.2", date: "1 December 2026", items: [
            "Fixed a crash on the Mac. Before: with a Bluetooth headset as the microphone (for example AirPods), the first try said \"The microphone could not start\" and the second try closed the app. Now: dictating works with a headset and the app stays open.",
            "The cause: the app expected the sound at the Mac's usual rate (48,000 per second) and a headset delivers 24,000. Now the app records with Apple's simpler recorder, which takes any microphone: the Mac's own, a headset or a USB microphone.",
            "You can switch microphones between dictations. Nothing else changed.",
        ]),
        Release(version: "0.1.1", date: "30 November 2026", items: [
            "Fixed on the Mac and iPad: the orange iCloud line (\"Looking for your words and texts in iCloud…\") lay across the whole window and covered the word Dictate in the side list and the heading In any app. It now sits inside the page, under the page title, as wide as the page, and the side list is free.",
            "The button \"Start without waiting\" is now an orange button at the right end of that line.",
            "The line now also says: \"First device with this app? Then there is nothing to wait for.\" Before, it only said it was looking. A device that holds nothing yet still waits for the file, or for your press, so texts from another device stay safe.",
            "Language packs: before, a language could show \"needs Apple's language pack, once\" with a Get it button even when the Mac already had that language. Now the app asks for English, Svenska and Deutsch by itself at its first start, one after the other, and shows Fetching… meanwhile. The Get it buttons stay as a second way.",
        ]),
        Release(version: "0.1", date: "30 November 2026", items: [
            "First version: you speak and tidy text comes out, on iPhone, iPad and Mac.",
            "Everything runs on your device with Apple's own listening and on-device writing help; nothing is sent to the internet.",
            "The voice recording is never kept.",
            "Mac: hold the hold key while you speak and the text lands where the cursor is, in any app.",
            "The hold key starts as the Globe key; Settings can change it to Right Option, Right Command or Right Control.",
            "Tap the key twice to lock it on for long texts; tap once more to stop; Escape cancels.",
            "While you hold or when it is locked, tap Shift to change the style and Control to change the language.",
            "A small dark pill at the bottom of the screen shows the sound, the language and the style.",
            "The text is typed in where your cursor is; your clipboard is never touched.",
            "Only if the app may not type (Accessibility off), the text goes to the clipboard and the pill says \"Copied — press ⌘V\".",
            "The Mac asks once for Microphone, Input Monitoring and Accessibility.",
            "The app lives in the menu bar, with a microphone mark that is red while it listens, and it has a window.",
            "iPhone and iPad: the page Dictate has a big round microphone button, then the text with Copy and Share.",
            "Languages: English, Svenska, Deutsch or Automatic.",
            "Styles: Tidied, Short, Polite, Notes and As spoken.",
            "On the Mac the app you are in picks the style; the page Styles lets you change each app.",
            "My words: names and special words, each with optional \"heard as\" spellings.",
            "Short phrases: say a short name and get the long text.",
            "Spoken commands in English, Svenska and Deutsch: new line, new paragraph, scratch that.",
            "Texts: everything you dictated, newest first, kept 30 days and on all your devices through iCloud.",
            "Settings: hold key, language, start at login on the Mac, permissions on the Mac, How it works, What's new and the version.",
            "How it works has a part \"Signs in this app\".",
            "Each part of the app has its own colour: Dictate blue, Texts purple, My words orange, Short phrases green, Styles pink, Settings indigo.",
        ]),
    ]
}
