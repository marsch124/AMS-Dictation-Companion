# AMS Dictation Companion 0.12 — specification

Bundle id `com.schabbauer.AMSDictationCompanion`. One multiplatform target (iPhone, iPad, Mac). Core package `DictationCore`.

## 1. What it does
- You speak; tidy text comes out.
- Everything runs on the device: Apple's own listening and Apple's on-device writing help.
- Your voice and your texts are never sent to the internet. The voice recording is never kept.
- The only download is the optional Whisper model on the Mac, once, if you turn it on (0.2).

## 2. Dictate on the Mac
- Hold the hold key while you speak; let go and the text lands where the cursor is, in any app.
- The hold key starts as the Globe key; Settings can change it to Globe, Right Option, Right Command or Right Control.
- Tap the key twice to lock it on for long texts; tap once more to stop.
- Escape cancels.
- While holding (or locked): tap Shift to change the style; tap Control to change the language.
- The Mac asks once for three permissions: Microphone; Input Monitoring (to notice the hold key); Accessibility (to insert the text).
- If the app may not insert text (permission missing), the text is put on the clipboard.
- The app lives in the menu bar only (microphone mark; red while it listens); no Dock icon (0.3).
- The big window does not open at start. It opens from the menu: "Open AMS Dictation Companion", "Texts", "Settings…", and holds My words, Texts, Styles and Settings.
- The big window never opens by itself (0.3.2; in 0.3 it opened at the first start while a permission was missing). A missing permission is said by the pill instead (§3).
- Window restoration (0.4): in 0.3.2 the big window opened by itself at the start again, because macOS reopened windows that were open when the app last quit. The app now never lets macOS restore its window; it opens only from the menu-bar menu or when the app is opened again.
- Opening the app again (Alfred, Finder, Spotlight) while it runs opens the big window (0.3.1).
- If the microphone is not visible in the menu bar, it is hidden behind the camera notch or in a menu-bar tidying app (0.3.1).
- The menu also has "Add word…" and "Fix last dictation…" (see §7).

## 3. The pill
- A small dark pill at the bottom of the screen, shown while listening.
- It shows the sound (moving bars), the live words, the style and the language (AUTO, EN, SV, DE). Layout since 0.10: see "Pill with two lines (0.10)" below.
- A lock mark in the pill means the key is locked on.
- When the text went to the clipboard, the pill says "Copied — press ⌘V".
- After every dictation (0.3.2) the pill stays 6 seconds with a green tick, "Typed in" (0.4.2; was "Pasted") (or "Copied — press ⌘V") and a button "Fix a word", which opens the Fix last dictation window (§7).
- Missing permission (0.3.2): about 2 seconds after the start the pill shows for 12 seconds an orange dot, "<Input Monitoring / Microphone / Accessibility> is not allowed" and a button "Allow" that opens the right page of System Settings.
- The pill takes clicks where it is drawn (0.5; the panel is only as big as the pill). Before 0.5 it let clicks through except while it showed a button.
- Live words (0.5): while speaking, the last 7 heard words show in grey after the style (§0.5). Replaced in 0.10 by two lines (below).
- Pill with two lines (0.10), left to right: (1) five thin coloured sound bars (`LevelBars`, unchanged); (2) a text block of exactly two lines of live words, fixed width so the pill does not jitter; (3) a stack of two small chips on the right: blue chip on top = the style (for example "Polite"), purple chip below = the language (for example "EN"). The old single row "EN Polite words…" is gone.
- Two-line wrap (0.10): the live text is wrapped at about 30 characters per line and only the last two lines are shown. The older line is on top, dim; the newest line is below, bright. New words roll in at the bottom: when the newest line is full, it moves up to become the older line.
- Before any words (0.10): top line "Listening…" (dim), bottom line the grey hint "⇧ style · ⌃ language".
- Size (0.10): height about 42 pt (was 26 pt), rounded corners 14 pt. The other states (Writing…, Typed in + Undo / Fix a word, missing permission) are unchanged.
- Guide (0.10): the pill part describes the two lines, the chips and the "Listening…" hint; signs "Two lines of words in the pill" (was "Grey words in the pill"), "Blue chip in the pill", "Purple chip in the pill"; What's new 0.10.
- Tap a chip (0.11, Mac): the chips are enabled (`allowsHitTesting`) only when the state is listening AND the key is locked (double tap of the hold key); the panel itself takes clicks in every state since 0.5 (`PillWindow.show` ignores its `takesClicks` argument). Then a click on the style chip (accessibility id `pill.style`) switches to the next style, a click on the language chip (`pill.language`) to the next language: the same actions as the Shift and Control taps. When the key is only held (not locked) the chips do nothing; chips are tappable only when locked. Hover help: "Change the style" / "Change the language".
- Hint (0.11): while listening and locked, before any words, the bottom line reads "tap a chip: style · language"; held (not locked) it stays "⇧ style · ⌃ language".
- Tap a word (0.11, Mac): for the 6 seconds of the Typed in state (Undo + Fix a word) the pill has a top row with the newest line of what was typed (the last wrapped line, same wrapping as the live text). Each word is a tap target, accessibility id `pill.word.<index>`. The token index is the number of words before the newest line plus the word's position in that line, i.e. the index into the word list of the whole last dictation. A tap opens "Fix last dictation" with that token already picked (before: the window opened with nothing picked and you picked the word there).
- Size (0.11): the Typed in pill with the word row is two rows with rounded corners 14 pt, like the listening pill. Undo (⌃⌥Z) and Fix a word (⌃⌥F) are unchanged.
- Language menu (0.12, Mac): the purple language chip (accessibility id `pill.language`, unchanged) is a small pop-up menu (before, 0.11: a click cycled to the next language one at a time). It lists exactly three entries, "English · EN", "Svenska · SV", "Deutsch · DE"; there is no Auto entry (Auto stays in Settings and the menu-bar menu, and the Control key still cycles Auto/EN/SV/DE). Choosing an entry sets that language, the same as the Control tap would. Hover help: "Choose the language" (was "Change the language"). The chip is still enabled only when the state is listening AND the key is locked. The blue style chip (`pill.style`) still switches to the next style on a click.
- Fix last dictation stays open (0.12, Mac): Save no longer closes the window (before, 0.11: it closed). After a Save the picked words and the Right spelling box are cleared, a green line "Saved to My words: <words so far>" shows (accessibility id `fixLast.saved`; the list grows with every Save in this opening), the heading reads "Saved. Click another word, or press Done.", and the Cancel button is called "Done". Before any save, Cancel and Escape close the window as before; after a save, Done and Escape close it. Each Save still posts `wordSavedFromPanel`, so the pill shows the "Saved to My words: <word>" note for 3 s.
- Pill (0.15, Mac): the Typed in pill is two lines of text (older dim, newest = tappable words, width 230, like the listening pill) with the tick on the left and two stacked icon buttons on the right: Undo (arrow.uturn.backward + ⌃⌥Z, `pill.undo`, only when undo is possible) and Fix a word (pencil + ⌃⌥F, `pill.fix`, returns). The style and language chips answer clicks also while holding the key (before: locked only); pill takes clicks while listening. Hint line: "click or press: ⇧ style · ⌃ language". iPhone and iPad unchanged.
- Pill note after a fix (0.18): "Corrected — learned <word>" when a word was added to My words; "Corrected" when the fix was only "Just this time". Details: section 0.18.
- Pill shortcuts (0.13 / 0.13.1) were REMOVED in 0.14: number keys, ⌃⌥ Space redo, slim pill, Settings › Pill shortcuts. Only ⌃⌥Z, ⌃⌥F and tap-a-word remain.
- Pill keys (0.16.3, Mac): Fix a word key is ⌃⌥Ä (key code 39, was ⌃⌥F = key code 3) because ⌃⌥F is AMS Hand Over's default "Capture full screen" global key; Undo unchanged (⌃⌥Z, key code 6); key codes and labels now live in `PillKeys` in DictationCore (`PillKeys.undo`, `PillKeys.fix`, `PillKeys.undoLabel`, `PillKeys.fixLabel`); matched by key position, so the label "Ä" is right for the Swedish layout (British: apostrophe key). Supersedes every older ⌃⌥F line above. Guide: How it works, Signs, What's new 0.16.3.
- Save mends the typed text (0.13, Mac): `canFixTyped` = `fixableCount > 0` (length typed) and the newest text record is the one typed; it ends when a real key goes down while this app is not active. With a word picked, Save → `WordLearning.corrected(text:selected:right:)` → `MacController.fixTyped`: the record's text is replaced, the window closes (the app hides), after 0.6 s Delete × count then typing of (leading space + corrected text); the pill shows Typed in 6 s again. Otherwise Save behaves as 0.12. Limits: a moved cursor (mouse click elsewhere) is not noticed; words are re-joined with single spaces.
- Save mends the typed text, 0.16.5 (Mac): Save no longer depends on "no key since the dictation". New `TextMender` (accessibility): takes the focused element of the front app (`AXFocusedUIElement`; for Electron/Chromium apps it first sets `AXManualAccessibility` on the app so the tree is exposed), reads its `AXValue`, finds the LAST occurrence of the dictated text, sets `AXSelectedTextRange` to it and re-reads the range to confirm the selection before anything is typed; then the corrected text is typed over the selection (leading space kept as dictated). Works after typing elsewhere, clicking around or waiting. Fallback only when the box cannot be read: the old way (Delete × count, then retype), allowed only if nothing was typed since (`canFixTyped`). Pill notes: success "Corrected" (appending at the end: "Added"); text not found and no fallback: "Word saved. Your text was not found — change it by hand" (the word is still saved to My words; before, silent). Hint lines in the Fix window: "the box you dictated into" (was "keep your cursor where it is"). Mac only; nothing changes on iPhone and iPad.
- Pill size (0.13, Mac): the button "Fix a word" is REMOVED from the Typed in pill (accessibility id `pill.fix` gone). Fixing stays: tap a word in the top row (0.11) or press ⌃⌥F while the pill shows (`KeyTap` unchanged). Undo (⌃⌥Z) stays. Guide: parts The pill and Fix a word no longer mention the button; What's new 0.13; iPhone and iPad unchanged.
- Guide (0.12): the pill part describes the language menu and that Auto is not in it; the Fix a word part describes the second word, the green line and Done; sign "Purple chip in the pill" says it opens a language menu (locked only); What's new 0.12. iPhone and iPad unchanged.
- Guide (0.11): the pill part lists tapping chips (locked only) and the word row; signs "Blue chip in the pill" and "Purple chip in the pill" say they are tappable only when locked, new sign "Word in the Typed in pill"; What's new 0.11. iPhone and iPad unchanged.
- Undo and drag (0.5): see §0.5.

## 4. Dictate on iPhone and iPad
- A page "Dictate" in the app.
- A big round microphone button: tap to start, tap to stop.
- Then the text, with Copy and Share.
- A keyboard for other apps (0.4): see §4a.

## 4a. Keyboard (iPhone and iPad, 0.4)
- A keyboard extension "AMS Dictation". Turn on once: Settings app › General › Keyboard › Keyboards › Add New Keyboard › AMS Dictation; tap it and turn on Allow Full Access (needed to read the hand-over item; nothing leaves the device). In any app the globe switches to it.
- Keys: a big blue microphone button "Tap to dictate"; a style button (tap steps through Tidied, Short, Polite, Notes, As spoken); delete; space; return; the globe (back to Apple's keyboard).
- Tapping the microphone opens the app with the URL `amsdictation://keyboard?style=<raw>` (`<raw>` = the raw value of the chosen style). The app starts listening at once: a full page with "Listening…", a big red Stop button and Cancel.
- Apple does not let a keyboard use the microphone, so the short trip into the app is needed. Since iOS 26.4 the way back is one tap on ◀ at the top left.
- Tap Done: the text is made in the chosen style. The page says "Ready — go back" (green tick), shows the text and "Tap ◀ at the top left to go back".
- Hand-over: one item in the shared keychain, in the app's own keychain group `D24ENP83QQ.com.schabbauer.AMSDictationCompanion`, key `keyboardHandoff`, value JSON `{id, text, made}` (`made` = the time it was made).
- Freshness: a text is used only within 10 minutes of `made`; an older one is dropped.
- When the keyboard appears again in the first app, it reads the item, inserts the text, and deletes the item. Without Full Access the keyboard cannot read the item; it shows "Turn on Allow Full Access" with the steps.
- Nothing changes on the Mac.

## 5. Languages
- English, Svenska, Deutsch, or Automatic (listens in all three and keeps the one that fits).
- One language per dictation.
- Mixing languages inside one sentence is not promised.
- All three languages listen with Apple's dictation listener (0.2), which is trained with My words.
- On the Mac, with Whisper on and ready, Whisper listens instead (Automatic: Whisper picks among the three).
- Menu bar (Mac): the menu lists Automatic, English, Svenska, Deutsch with a tick by the chosen one. Control in the pill and the Settings picker work too.

## 6. Styles
- Tidied: your own words, no "um", commas and full stops.
- Short: for messages.
- Polite: for mail.
- Notes: bullet points.
- As spoken: every word.
- On the Mac the style is picked by the app you are in: Mail is Polite, Messages is Short, Notes is Notes, all other apps are Tidied.
- The page "Styles" lists the apps and lets you change each.

## 7. My words
- Names and special words it must spell right.
- Each has optional "heard as" spellings that get replaced by the word.
- The listening learns the words (Learn My words, 0.2): they are handed to Apple's dictation listener as hints with every dictation, and to Whisper as its prompt; "heard as" replacements still apply afterwards.
- Use counter (0.18): under each word the page shows "Fixed N times" (N = how often that word fixed a dictation). Counts start at 0.18; older words start at 0. Details: section 0.18.
- Footnote on the page: "The listening learns these words from your next dictation on."
- Mac, two quick ways from the menu bar menu (0.3), each a small floating window, no big window needed:
  - "Add word…": fields "Word" and "Heard as (optional)"; Cancel and Save (Escape is Cancel, Return is Save).
  - "Fix last dictation…" (also from the pill button "Fix a word", 0.3.2): shows the last dictated text, each word a button; click the wrong word (and a neighbour when one word was written as two); box "Right spelling"; Save adds the right spelling to My words with the wrong one under "Heard as", or adds the wrong one to the "Heard as" of a word already in My words. 0.8 look: no heading inside the window (title bar only); words tinted blue/purple/pink/green/indigo in turn (picked = orange); "Heard as" purple; "Right spelling" green + green frame; "Or click the words it got wrong" in the part colour. Pill shortcuts (0.8): while the pill shows ✓ + buttons, ⌃⌥Z = Undo (if offered), ⌃⌥F = Fix a word; `KeyTap` sends `.combo(keycode)` for Control+Option+key (Z=6, F=3); the keys are printed on the buttons. 0.9: the "+ Add a word" button is REMOVED (it duplicated Save): Save is enabled whenever Right spelling is filled; with no word picked `WordLearning.learn(wrong: "")` adds a plain word with no Heard as; the right spelling field also shows when nothing is dictated yet. (0.8 had a blue capsule "+ Add a word" at the top left with a one-line explanation (0.8; was a small orange text top right in 0.7): opens the Add word window in place of this one (`SmallPanels` skips hiding the app when replacing). After Save here or in Add word, notification `wordSavedFromPanel` makes the pill show the note "Saved to My words: <word>" for 3 s. Spelling check (0.6): under the box, `SpellNote` asks `NSSpellChecker` (language of the dictation: en/sv/de, else the Mac's) about each typed word; all known → green tick "In the dictionary"; otherwise orange "Not in the dictionary — check the spelling" and up to 4 `guesses` as buttons ("Did you mean"), a tap replaces the text. Advice only: Save is never blocked. Greyed out until something has been dictated; "Nothing dictated yet." if there is nothing.

## 8. Short phrases
- Say a short name (for example "my address") and get the long text.

## 9. Spoken commands
| English | Svenska | Deutsch |
|---|---|---|
| new line | ny rad | neue Zeile |
| new paragraph | nytt stycke | neuer Absatz |
| scratch that | stryk det | streich das |

## 10. Texts
- Everything you dictated, newest first.
- Kept 30 days.
- On all your devices through iCloud.
- Each row can be copied again (Copy) or Remove.

## 11. Settings
- Hold key, language, start at login (Mac), permissions (Mac), How it works, What's new, version number.
- Mac (0.3): Settings opens from the menu bar menu ("Settings…"); there is no Dock icon.
- Row "My words" in "Languages on this device": "Learned (N words)" or "No words yet"; while English or German still waits for its dictation pack, it adds "— Deutsch after its update".
- Mac: section "Whisper (Mac)" with switch "Use Whisper"; states "Not on this Mac — about 1.6 GB, fetched once when you turn it on", "Downloading… 42 %" (Cancel), "Preparing… the first time this takes about 10 minutes", "Ready" (green tick, Remove Whisper), "On this Mac, switched off" (Remove Whisper), "Could not download" / "Could not start Whisper" (orange dot, Try again).
- How it works has a part "Signs in this app". Its first line (0.16.4, `guide-course`, "Course: learn it with a practice screen") opens https://claude.ai/artifact/KULR5iqrVBfvJPSjp8M489 in the browser.

## 12. Colours of the parts
Dictate blue, Texts purple, My words orange, Short phrases green, Styles pink, Settings indigo. Never teal.

## 13. Signs
| Sign | Meaning |
|---|---|
| Microphone with a small D in the menu bar | The app (click for its menu) |
| Red microphone with a D in the menu bar | Listening |
| Pill with moving bars | Listening |
| Green tick in the pill | The text is in |
| Undo in the pill | Removes the text just typed |
| Two lines of words in the pill | What it hears right now (a preview); dim top line = older words, bright bottom line = newest |
| Blue chip in the pill | The style |
| Purple chip in the pill | The language; tap it (key locked) to choose English, Svenska or Deutsch |
| Lock mark in the pill | Locked on |
| Orange dot on a Settings permission row or in the pill | Permission missing |
| Green tick on a Settings permission row | Permission given |
| Two letters EN, SV or DE on a text row | Its language |
| Blue microphone on the keyboard | Tap to dictate in AMS Dictation |
| Green tick "Ready — go back" | The text waits for the keyboard |
| No sound — is the microphone muted? | The recording was silent |
| Green tick by Whisper (Settings) | Whisper is ready |
| Tick by a language in the menu bar menu | The chosen language |
| Word with a coloured background in Fix last dictation | The words that were heard wrong |
| Green tick under Right spelling | The Mac's dictionary knows this spelling |
| Orange mark under Right spelling | The dictionary does not know it; check it or tap a suggestion |

## Not in 0.2
- A keyboard for iPhone and iPad: later.
- Whisper on iPhone and iPad.
- Mixing languages inside one sentence.

## How 0.1 is made (technical notes)
- **Listening:** Apple's Speech framework on the device. English (`en-GB`) and German (`de-DE`) use `SpeechTranscriber`; Swedish (`sv-SE`) is only known to `DictationTranscriber`, so Swedish uses that one (checked on a Mac with macOS 26.6 on 30 November 2026). On the Mac the voice is recorded with `AVCaptureSession` + `AVCaptureAudioFileOutput` and a chosen `AVCaptureDevice` (the built-in one is found by `transportType == kAudioDeviceTransportTypeBuiltIn`), 16,000 Hz, one channel, 16-bit, into a short sound file in the temporary folder; the file is read only after `fileOutput(_:didFinishRecordingTo:)` (3 s limit). iPhone and iPad keep `AVAudioRecorder` (same format, sound level read from its meter 20 times a second; before 0.1.2: `AVAudioEngine` with a tap). The file is read by `SpeechAnalyzer(inputAudioFile:)`, and removed right after. Each language needs Apple's language pack once (`AssetInventory`); Settings and the Dictate page show "Get language pack" when one is missing.
- **Automatic language:** the same sound is heard once per ready language, at the same time. Each listener reports how sure it was (the average word confidence). Measured: about 0.9 for the right language, under 0.5 for a wrong one. `LanguagePick.pick` keeps the surest one (a little weight for how well the text reads as its language, a small head start for the language used last). If the best is under 0.7 sure (0.6 before 0.1.3), nothing is written and the app says "I could not make that out".
- **Tidying:** first by rule (`Rules.tidy`: scratch that, filler sounds per language, My words, new line / new paragraph, spaces and capitals). Then, only for `Style.usesWritingHelp` (Short, Polite, Notes), Apple's on-device writing help (`FoundationModels`, `LanguageModelSession`) rewrites the text; it is woken up when the listening starts and gets 5 seconds. Its answer is used only if `Styles.accepts` passes: about the same length, at least 70–80 % of its longer words come from the original, at least 50–60 % of the original's longer words are still there, no "Sure / Here is / Subject:" opening, a question stays a question. Otherwise the rule-tidied text is used. Short phrases are put in last, so they are never rewritten.
- **Mac hold key:** a listen-only keyboard watch (`CGEvent.tapCreate`, needs Input Monitoring). It never changes what is typed. The microphone goes on 0.18 seconds after the key goes down, so a tap or a shortcut with that key never switches it on. A press under 0.3 seconds is a tap; a second tap within 0.4 seconds locks on (`KeyGesture`).
- **Mac insert (0.4.2):** the text is TYPED: `TypingPlan` cuts it into pieces of at most 20 UTF-16 letters (macOS limit per event) and line breaks; each piece is one key-down/up pair with `keyboardSetUnicodeString`, each line break is Shift-Return (keycode 36), 2 ms apart (`CGEvent.post`, needs Accessibility). The clipboard is never touched. Without Accessibility the text goes on the clipboard and the pill says "Copied — press ⌘V". Before 0.4.2: clipboard + ⌘V, then only plain text restored — a copied picture/file was lost.
- **Styles page:** on the Mac only (iPhone and iPad cannot know which app the text goes to; there the style is picked on the Dictate page).
- **Data:** one file `Documents/dictation.json` in the iCloud container `iCloud.com.schabbauer.AMSDictationCompanion`, merged per record, with a local copy and daily safety copies on each device (`App/Sources/Store.swift`, ported from AMS Health Mgt's safe store).
- **Not tried on real devices in 0.1:** the hold key, the insert and the microphone on a real Mac with the three permissions given; the iPhone and iPad page with a real voice; iCloud between two devices.

## Pictures and look checks
- iPhone and iPad: `xcrun simctl launch <sim> com.schabbauer.AMSDictationCompanion -sample -part:<dictate|texts|words|phrases|settings> [-listening] [-show:guide|news]`, then `simctl io screenshot`.
- Mac: build a look-only copy under its own bundle id without the sandbox (`PRODUCT_BUNDLE_IDENTIFIER=com.schabbauer.AMSDictationCompanion.lookcheck CODE_SIGN_IDENTITY=- CODE_SIGN_ENTITLEMENTS=""`), then `Tools/mac-picture.sh <app> <out.png> -day|-night -part:<part> [-pillDemo:listening|locked|working|copied]`. It opens behind the owner's work and closes again.
- `Tools/guide-pictures.py <folder>` shrinks pictures named `guide-<what>-light|dark.png` into the asset catalogue; `Guide.parts` names them without the `-light` / `-dark` ending.
- `-sample` uses invented data in memory: nothing is read or written, no microphone, no keyboard watch.

## 0.1.1 (30 November 2026)
- The orange iCloud notice no longer covers the whole window: it is drawn with `safeAreaInset(edge: .top)` on each page inside the detail column / tab (`RootView.page`), not on the whole split view. Before, it hid the side list and the page headings on Mac and iPad. Its button "Start without waiting" is an orange button at the right end of the line.
- The notice also says "First device with this app? Then there is nothing to wait for." A device that holds nothing yet still never decides by itself that there is no file; it waits for the file or for the button, which protects texts from another device.
- Language packs: `Dictation.checkLanguages()` calls `fetch` once per start for every language whose state is `needsDownload` (English, Svenska, Deutsch, one after the other); the page shows "Fetching…" meanwhile. The "Get it" / "Get language pack" buttons stay as a second way.
- Launch word `-notice:looking|waiting|damaged` shows the notice for pictures.

## 0.1.2 (1 December 2026)
- Crash with a Bluetooth headset as the microphone (for example AirPods): the log said "Failed to create tap due to format mismatch" (input hardware 1 channel 24,000 Hz, tap format 48,000 Hz). `installTap` raises an Objective-C exception, which Swift cannot catch; it left the main thread's task state broken, and the app then crashed in SwiftUI's next layout pass.
- Fix: `Recorder` now uses `AVAudioRecorder` (16,000 Hz, one channel, 16-bit), which takes any microphone; the microphone can be switched between dictations.
- Rule: never use an `AVAudioEngine` input tap in this app.

## 0.1.3 (1 December 2026)
- "Writing…" never ended: `SpeechAnalyzer(inputAudioFile:)` never finishes its results for a file with 0 frames (measured with an empty CAF: no answer after 25 s; silence, noise, a hum and a 0.15 s sound all answer in 0.1–0.3 s). Up to 0.1.1 the recording was still open when read, so it looked empty every time; since 0.1.2 it is closed first.
- `Listener.hear` returns an empty result for recordings under 0.3 s ("Nothing heard").
- `withTimeLimit` (DictationCore, tested) races the work against a timer and does not wait for the stuck work; a task group would wait for its children.
- Limits: 10 s plus the recording length per listener, 5 s for `Tidier.rewrite`. When one passes, the app goes on with what it has or says "Nothing heard".
- 0.15.2: `Dictation.finish(liveText:)` — when the file listener gives nothing or is not sure, the live words from the pill (`LiveWords.tail`, captured before `live.stop()`) are used (confidence 0.5, language = the only chosen one, else the last heard). "Nothing heard" then means the pill showed no words either.
- 0.15.3: with pill words present the file listener gets only 2.5 s + length/3 (Whisper at most 3 s), then the live words are used. Before, the wait was 10 s + length, which showed as a long "Writing…".
- 0.15.4: the pill keys ⌃⌥Z / ⌃⌥F no longer clear `fixableCount` / `undoCount` in `handle(.key)` (they fired as plain keys before the combo), so Save in Fix mends the typed text after opening it by key. Fix window explains when it cannot mend.
- 0.15.5: Fix with no word picked and `canFixTyped` → `MacController.appendTyped` types " " + the field text at the end of the dictation (entry text updated, undo count grows); otherwise the old add-to-My-words.
- 0.16: Fix window: with a word picked a segmented choice Change it / Add before it / Add after it (`WordLearning.inserted`, data test); adding goes through `fixTyped` (whole text retyped), not into My words; Save grey when the text cannot be reached.
- 0.16.3: Fix a word key is ⌃⌥Ä (key code 39, was ⌃⌥F = key code 3) because ⌃⌥F is AMS Hand Over's default "Capture full screen" global key; Undo unchanged (⌃⌥Z, key code 6); key codes and labels now live in `PillKeys` in DictationCore (`PillKeys.undo`, `PillKeys.fix`, `PillKeys.undoLabel`, `PillKeys.fixLabel`); matched by key position, so the label "Ä" is right for the Swedish layout (British: apostrophe key). Supersedes every older ⌃⌥F line above. Guide: How it works, Signs, What's new 0.16.3.
- 0.16.5: Save in Fix last dictation mends the text through Accessibility (`TextMender`, see §3 "Save mends the typed text, 0.16.5"); pill notes "Corrected" / "Added" / "Word saved. Your text was not found — change it by hand".
- `LanguagePick.leastSure` is now 0.7 (was 0.6): noise alone was heard as "you" by one listener at 0.63.

## 0.1.4 (1 December 2026)
- "Start without waiting" is remembered per device (UserDefaults `startedWithoutWaiting`). Before, `.looking` came back at every start while the device held nothing (no dictation had been saved yet). With the key set and nothing on the device, `load()` goes straight to `.ready`; a later save still merges with the shared file if it appears, and a file that holds nothing is never written.

## 0.1.5 (1 December 2026)
- Mac microphone: setting `microphone` (`builtIn` | `system`), default `builtIn`. `builtIn` records from the Mac's own microphone; `system` follows the Mac's Sound settings (then a menu bar app that switches the Mac's microphone, such as AMS Mic Check, decides). Settings shows a line with the microphone in use. Before: always the system one, and AirPods Max need about 3 s to switch on, so the first words were lost.
- Measured on his Mac: a sentence played on the Mac's speakers. The own microphone heard "Please send me the report before driving."; the AirPods Max heard nothing.
- A recording with no sound at all shows "No sound — is the microphone muted?" (pill on the Mac, Dictate page). In a quiet room the loudest moment was -23 dB, so the silence limit `Recorder.silentBelow` is -70 dB of the loudest moment.
- Tidied is instant: `Style.usesWritingHelp` is false for Tidied and As spoken, so only the rules run (0.002 s measured, about 1-2 s from letting go to the text). Writing help took 4.0-10.1 s. Short, Polite and Notes still use it. The Tidied line in the style list ends with "Instant."
- A second key press while the text is being written can no longer finish the same recording twice.

## 0.2 (1 December 2026)
**Learn My words (all devices)**
- All three languages now use `DictationTranscriber` (before: English and German used `SpeechTranscriber`, which ignores My words; Swedish already used `DictationTranscriber`). My words go in as `AnalysisContext.contextualStrings[.general]` with every dictation, so a new or changed word counts at once; nothing is built or stored.
- Measured 1 Dec 2026 on the owner's Mac (macOS 26.6, M1 Max) with `say` files and invented names "Brixtorp", "Annika Quellmar": `DictationTranscriber` + hints wrote both names right in English and Swedish; without hints "Brito … Anika Wilma"; `SpeechTranscriber` with hints still "Brickstalk … Anika Quelma".
- Tried and NOT used: a custom language model (`SFCustomLanguageModelData` with phrase counts, templates and X-SAMPA pronunciations, `SFSpeechLanguageModel.prepareCustomLanguageModel`, ~1.3 s to build) handed to `DictationTranscriber(contentHints: [.customizedLanguage(modelConfiguration:)])` changed nothing in the new `SpeechAnalyzer`; it only worked with the old `SFSpeechRecognizer`. The German model would not even build while the German dictation pack was missing.
- English and German pick `DictationTranscriber` only when its pack is installed for the app (`AssetInventory.status == .installed`); otherwise they keep `SpeechTranscriber` (0.1 behaviour), and `Dictation.checkLanguages()` fetches the dictation pack quietly once per start (`Listener.installDictationPack`).
- Confidence with hints, `DictationTranscriber`: right language 0.93–0.98 (one Swedish sentence with both odd names 0.67), wrong language at most 0.48. `SpeechTranscriber` German on an English sentence was 0.89 — the dictation listener separates the languages better.
- `LanguagePick`: besides ≥ 0.7, a winner from 0.6 is taken when it has three words or more and leads the next language by 0.2 (`sureWithLead`, `lead`; test `testAClearWinnerMayBeALittleLessSure`). Hiss heard as "you" (one word, 0.63) is still refused.
- "Heard as" replacement (`Rules.tidy`) still runs after listening.

**Whisper on the Mac (optional)**
- WhisperKit (argmax, MIT) as a Swift package; model `openai_whisper-large-v3-v20240930_turbo` (1,638 MB; WhisperKit's pick "on macOS for maximum speed and accuracy"), stored in the app's Application Support/Whisper; `ready.txt` there marks a model that was downloaded and loaded once (the tokenizer is fetched during that first load). Fetched once from Hugging Face (argmax's public Whisper models).
- Settings section "Whisper (Mac)": switch "Use Whisper". First turn-on: "Downloading… 42 %" with Cancel; then "Preparing… the first time this takes about 10 minutes"; then "Ready" with a green tick. Failure: "Could not download" with "Try again". "Remove Whisper" deletes the model and turns it off.
- When on and ready, every Mac dictation is heard by Whisper first. Automatic: `detectLanguage` gives the probability of every language; the best of English, Svenska, Deutsch is taken, then `transcribe` with that language fixed, temperature 0, no timestamps. My words are the prompt (`promptTokens`, the words joined by commas). Segments Whisper thinks hold no speech (`noSpeechProb` ≥ 0.6) are dropped; nothing left → Apple's listening.
- Whisper's listening runs under `withTimeLimit(4 s + a third of the recording)`. If Whisper is not ready, fails or is too slow, Apple's listener is used, so the text still comes. iPhone and iPad never use Whisper.
- Mac sandbox: the outgoing-network permission is added only for the model download. Voice and texts are never sent anywhere.

**Language from the menu bar (Mac)**
- The menu under the microphone mark lists Automatic, English, Svenska, Deutsch directly, with a tick by the chosen one (before: a sub-menu "Language").

**Paper fixes**
- §13 Signs now lists "No sound — is the microphone muted?" (owed from 0.1.5).
- The keyboard line no longer promises 0.2; the iPhone/iPad keyboard comes later.

**Measurements**
Measured 1 Dec 2026 on the owner's Mac (MacBook Pro M1 Max, macOS 26.6.2) with the app's own `WhisperEngine`, `Listener` and `Recorder` (copied unchanged into a test program):
- Whisper download through `WhisperEngine.download`: 1,573 MB in about 7 minutes. First load (the Mac prepares the model for its neural chip): 526 s. Every later load: 2.3–2.5 s (5.7 s once while other builds ran).
- Spoken files (`say -v Daniel|Alva|Anna`, 16 kHz, 9 sentences, 3 per language, with the invented names): Whisper wrote all 9 exactly right, names included, right language on Automatic every time; 0.94–1.14 s each (Automatic 0.96–1.09 s, after the fix below).
- Bug found and fixed before shipping: WhisperKit's `detectLanguage` reports only the language it picked, so "best of three" read the other two as 0 and wrote the wrong language label (text was still right). Now Automatic lets Whisper find the language in the same pass (`detectLanguage: true`, `language: nil`) and maps a pick outside the three (Norwegian, Danish → Swedish; Dutch → German); one pass instead of two, 0.5 s faster.
- Real microphone: sentences played on the Mac speakers (`say -a 79`), recorded by the app's `Recorder` with the Mac's own microphone (recordings 5.0–5.3 s, loudest −8 to −19 dB, each file removed right after):
  - English: Apple 1.23 s "Please send the Brixtorp record to Annika Quellmar before Friday" (0.80); Whisper 1.03 s, exactly right.
  - Swedish: Apple 0.41 sure → nothing written the first time, 0.62 "… Brixtorp transporten …" the second; Whisper 1.15 s, exactly right both times.
  - German (Apple's German dictation pack could not be fetched from a test program): Whisper 1.00–1.07 s "Bitte schickt den Bericht an Annika Quellmar vor Freitag." (one letter off) three times.
  - While other conversations were building apps (load average 38), Whisper took 2.7–3.0 s and once 5.7 s (past its limit → Apple's listening took over, as designed).
  - Seen once and not again in 6 more recordings: a third recording straight after two others came out 0.01 s long (then nothing is written, as for any recording under 0.3 s).
- NOT tried for real: the Whisper download and preparation inside the sandboxed TestFlight app (same code, own folder; the first preparation will take about 10 minutes there too), the switch and states on screen with a real model, the menu bar list (built with SwiftUI's inline picker), Apple's German dictation pack (fetched by the app itself).


## 0.2.1 (1 Dec 2026)
- The Mac app file is "AMS Dictation Companion.app" (PRODUCT_NAME with spaces); the module and the executable keep the name AMSDictationCompanion, so no code changed. Bundle id unchanged.

## 0.3 (1 December 2026)
**The app lives in the menu bar (Mac only)**
- Before: Dock icon, and the big window opened at every start. Now: no Dock icon, and the window stays closed until asked for.
- Technical: `NSApp.setActivationPolicy(.accessory)` at launch. The main `Window` uses `.defaultLaunchBehavior(.suppressed)`, unless a permission is missing (first start) or a launch word asks for it (pictures and checks).
- The menu under the microphone mark: language list, "Add word…", "Fix last dictation…", "Open AMS Dictation Companion", "Texts", "Settings…", Quit as before.

**Add word… (menu bar)**
- A new `Window` scene "addWord" with `.windowLevel(.floating)` and `.windowResizability(.contentSize)`: a small window above the app you are in.
- Fields "Word" and "Heard as (optional)"; Cancel and Save; Escape is Cancel, Return is Save. Save writes into My words like the page does; the word counts from the next dictation on.

**Fix last dictation… (menu bar)**
- A new `Window` scene "fixLast" with `.windowLevel(.floating)` and `.windowResizability(.contentSize)`.
- Shows the text dictated last, each word as a button. Clicking selects a word (a coloured background, a sign in §13); neighbouring words can be selected too, for one word written as two (example: "lind quist" for "Lindqvist", invented).
- The misheard phrase is the selected words from first to last, punctuation trimmed (`WordLearning.misheard`).
- The box "Right spelling" fills with the clicked words; the owner types the right spelling; Save.
- The rule is `WordLearning.learn(wrong:right:words:)` in DictationCore, with a data test: if the right spelling is already a word in My words, the wrong phrase is added to its "Heard as"; otherwise a new word is added with the wrong phrase under "Heard as". Nothing is added twice.
- From the next dictation on, `Rules.tidy` replaces the mistake. The text already written is not touched.
- The menu item is disabled until something has been dictated; with no text the window says "Nothing dictated yet."

**Paper**
- How it works: the Mac part (menu bar only, window from the menu), the My words part (two quick ways), a new part "Fix a word from the menu bar" (picture `guide-mac-fix`). §13 gets one new sign. `Guide.appVersion` is "0.3"; nothing changes on iPhone and iPad.

**Seen before shipping (1 Dec 2026, Mac look copy with invented sample data)**
- Fix last dictation by day and by night: words laid out like a sentence, a picked word filled orange, "Heard as" shows it without its comma, Right spelling filled, Cancel and Save side by side (the guide picture). First try had a big empty space under the text box; now the window is as tall as its content.
- Add word by night: first try opened 900 points wide, then cut off; now 440 × 250 points with the heading, both boxes and Cancel/Save (`WordEditor(sheetHeight:)`).
- The app runs as a menu-bar app: `lsappinfo` reports `ApplicationType = UIElement` (no Dock icon).
- Rule test `testFixLastDictationLearnsTheRightSpelling` green (32 rule tests); a screen test `testFixLastDictationWindow` (Mac) was written, not run locally.
- NOT tried for real: the two new menu items in the real menu bar (opening, focus above another app), the first start without permissions opening the window by itself, Escape/Return in the small windows.
- `Tools/winid` now also finds floating windows (layer up to 20; measured 19) and skips SwiftUI's hidden 500 × 500 helper window.

## 0.3.1 (1 December 2026)
- `applicationShouldHandleReopen` posts a notification; the menu-bar mark's view (always alive) opens the "main" window with `openWindow` and activates the app.
- Found 1 Dec: the owner's menu bar had no room right of the notch (macOS 26 shows status items only there), so the Dictation microphone was hidden in AMS Tidy Bar's drawer.
- Nothing changes on iPhone and iPad.

**Seen before shipping:** the Mac look copy started with only the small Add word window (big window suppressed); `open` on the running app (what Alfred, Finder and Spotlight do) made the 860 × 600 main window appear. Not tried: Alfred itself on his Mac.

## 0.3.2 (1 December 2026)
- Before (0.3): the big window opened at start whenever macOS reported a missing permission. Now: `MacLaunch.mainWindow` is suppressed unless launch words ask for it; it opens only from the menu or on reopen (0.3.1).
- `PillState` gets `.done(String)` ("Pasted" / "Copied — press ⌘V", green tick, "Fix a word" button) and `.missing(Permission)` (orange dot, "<name> is not allowed", "Allow" button).
- `PillState.takesClicks` is true only for those two states; the pill panel has `ignoresMouseEvents = false` only then, otherwise clicks pass through. (Replaced in 0.5: the pill takes clicks where it is drawn.)
- `MacController.showFor(seconds:)` shows a state and hides it again: 5 s for `.done`, 12 s for `.missing`.
- `sayMissingPermission()` runs 2 s after the start and shows `.missing` for the first permission not given (Input Monitoring, Microphone, Accessibility).
- The small windows (Add word, Fix last dictation) are AppKit `NSPanel`s (`SmallPanels`, level floating) instead of SwiftUI `Window` scenes, so the pill can open them. Closing hides the app, so the keyboard returns to the app you were writing in.
- Guide: pill part gets the Fix a word and "is not allowed" lines; part "Fix a word" (was "Fix a word from the menu bar"); Mac part drops the window-by-itself line; signs "Green tick in the pill" and the orange dot also in the pill.
- Nothing changes on iPhone and iPad.

**Seen before shipping (Mac look copy, invented sample data):** the Fix last dictation panel (opened by `-open:fixLast`, now an NSPanel) by day; the pill states "✓ Pasted · Fix a word" by night and "• Input Monitoring is not allowed · Allow" by day (`-pillDemo:done|missing` on the Dictate page). Rule tests green. NOT tried for real: clicking the floating pill's buttons on his screen, the start-up permission note, the keyboard going back to the app after Save.

## 0.4 (1 December 2026)
- NEW: keyboard extension for iPhone and iPad (§4a): URL `amsdictation://keyboard?style=<raw>`, hand-over through the shared keychain item (group `D24ENP83QQ.com.schabbauer.AMSDictationCompanion`, key `keyboardHandoff`, JSON `{id,text,made}`), fresh for 10 minutes, inserted when the keyboard appears and then deleted; Full Access required.
- Mac fix: macOS state restoration reopened the big window at the start (the 0.3.2 symptom, cause found). The app now never lets macOS restore its window.
- Guide: new part "Keyboard (iPhone and iPad)" (no picture yet), two new signs; `Guide.appVersion` is "0.4".

## 0.4.1 (1 December 2026)
- Menu-bar mark (his pick 6 of six drawn options): SF Symbol `mic` (14 pt, regular) with a heavy 8 pt "D" at its bottom right, drawn into one 17×16 pt NSImage (`MenuBarIcon`). Template (black/white with the menu bar) when idle; `mic.fill` + D in system red while listening.
- His Mac: the status item's stored place ("NSStatusItem Preferred Position Item-0") was 1137, behind the camera notch; set to 100 so it shows between AMS Tidy Bar's drawer dots and the headphones.

## 0.4.2 (1 December 2026)
- His ask: "Sometimes I have something already copied and that is then overwritten." The Mac now types the text instead of pasting it (see Mac insert). Rule `TypingPlan` + data test. Pill word "Typed in".

## 0.4.3 (1 December 2026)
- His ask: "access Dictation History by right clicking the menu icon". The MenuBarExtra menu (opens on left and right click) gets a submenu History: a hint line "Click a text to type it in again", the last `HistoryLine.count` = 10 live texts newest first, each `HistoryLine.line` = "HH:mm" today or "d MMM" earlier + two spaces + the text flattened to one line, cut at 45 letters with "…"; empty → "Nothing dictated yet"; then All texts… (opens the Texts page). A click types the text in 0.35 s later (after the menu closes) with `Inserter.insert` — never the clipboard, unless Accessibility is off.
- 0.4.2's Mac build (14) failed to archive (the release ran while 0.4.3 was being written in the same folder); the Mac gets 0.4.2's change with 0.4.3. iPhone/iPad build 14 = 0.4.2.

## 0.4.4 (1 December 2026)
- His ask: "the D one pixel to the right, not bold". `MenuBarIcon`: canvas 18×16 pt (was 17), D = system font 8.5 pt regular (was 8 pt heavy), still drawn at the right edge, y −1.

## 0.4.5 (1 December 2026)
- His asks: "the pill is centred and in the way of the text field": the pill panel (460×60) is placed at the bottom-left of the visible area of the screen with the mouse (x +4, y +4), its content aligned bottom-leading. "Delete all padding": capsule height 26 pt (was 36), horizontal padding 8 (was 16), spacing 6 (was 10); pill buttons padding 8×2 (was 10×4). "Nothing bold": every text and symbol in the pill uses the regular weight; lock is `lock` (was `lock.fill`). "Waves coloured, much lighter": `LevelBars` = 5 capsules 1.5 pt wide (was 3), max 16 pt high (was 22), 2 pt apart, colours blue, purple, pink, orange, yellow at 0.9.
- "Slightly see-through, maybe a slider": Settings › Dictating › Pill see-through, 0…70 % in 5 % steps, default 15 % (`PillLook`, UserDefaults `pillSeeThrough`); applied as the panel's alphaValue = 1 − see-through.

## 0.4.6 (1 December 2026)
- His "move it back half ways" (photo: the pill sat over the sidebar in the corner): pill panel's middle at visibleFrame.minX + width/4 (between the 0.4.5 corner and the old middle), y +4; content centred in the panel.
- His same photo showed three texts run together ("…nowOkay, I'm trying…"): his store holds three separate dictations at 17:27:13, :23 and :42 — not a typing fault. Texts typed one after the other get no space between them (the app cannot read what is before the cursor).

## 0.4.7 (1 December 2026)
- His "move it up 10": pill panel y = visibleFrame.minY + 14 (was +4).

## 0.5 (2 December 2026)
Mac only; nothing changes on iPhone and iPad.
- Space between dictations: when you dictate again into the same app within 60 seconds (`Joiner.within`), a space is typed first, so texts never run together (before: "…nowOkay"). Rule `Joiner.needsSpace`: no space when the new text starts with . , ; : ! ? ) … » ” ' ’.
- 0.21, looks before the cursor (his find: "space before all dictations"): `Joiner.needsSpace` now also takes `before` = `TextMender.characterBeforeCursor()` — the focused element's `AXSelectedTextRange`, then `AXStringForRange` of the one UTF-16 unit before it (fallback: `AXValue`, composed character at location − 1). Space only when `before` is not nil, not whitespace/new line and not an opening mark `( [ { « “ ‘ " / - – —` (`Joiner.opening`). nil (cursor at 0, no Accessibility, box unreadable) = no space. The same-app-within-60-s rule and the hugging marks (`Joiner.hugging`) are unchanged. Data test `testSpaceOnlyWhenAWordStandsBeforeTheCursor`.
- 0.22, capital only at sentence start (his pick of my ideas): `TextMender.characterBeforeCursor` became `textBeforeCursor(max: 40)` ("" at position 0, nil = unreadable; AXStringForRange of up to 40 units, fallback AXValue widened to whole characters); the space rule uses its `.last`. `Capitals.adjust(text, before:, language:, keep:)`: unchanged when `before` is nil, language is .de, or `atSentenceStart` (trailing spaces/tabs/no-break spaces dropped; empty, new line, or last char after closers `) ] ” ’ " ' »` is one of `. ! ? …`, or the current line holds only list/heading marks `- – — • * # > ) .` and digits). Otherwise the first letter is lowered unless the first word is I / I'm / I'll…, has another capital (NASA, McKay), is in My words (`liveWords`, exact case), or (English only) is in `Capitals.proper` (days, months, languages, nationalities, Christmas, Easter, God), or NLTagger `.nameType` tags it personal/place/organisation. In `MacController.type` the changed text is saved back to the entry (`store.add`, same id) before typing, so Fix/TextMender finds it. Data test `CapitalsTests`. Mac only; iPhone keyboard unchanged.
- 0.23, switch "Space between dictations" (his pick): Settings (Mac), under Pill see-through, `@AppStorage(Joiner.switchKey = "spaceBetween")`, standard on; id `settings.spaceBetween`; footnote changes with the state. `Joiner.needsSpace(..., on:)` returns false when off; `MacController.type` reads the UserDefaults value (missing = on). Capitals unaffected. Data test: one more line in `testSpaceOnlyWhenAWordStandsBeforeTheCursor`.
- Undo in the pill: after a dictation the pill shows "Typed in", then two buttons: "Undo" (SF symbol arrow.uturn.backward) and "Fix a word". Undo removes the text just typed: it presses Delete once per letter, including the leading space.
- Undo is offered only until you press any key or click elsewhere; after a key press the Undo button disappears. The text stays in History. When the text went to the clipboard (Accessibility off), there is no Undo.
- Drag the pill: drag it with the mouse to any place; it stays there next time. The place is saved as its spot on the screen, relative to the screen's edges. (removed in 0.20)
- Settings › Dictating has "Pill place" with a button "Put back" (SF symbol arrow.counterclockwise) that returns the pill to the standard place (bottom, a quarter in from the left, 14 points up). (removed in 0.20)
- The pill now catches clicks where it is drawn; the panel is only as big as the pill. Before: it let clicks through (except while it showed a button). This replaces the click-through rule of 0.3.2.
- Live words: while you speak, the pill shows the last 7 words it hears, in grey, after the style, with "…" in front when there were more (rule `Joiner.tail`).
- The live words are a quick preview from Apple's listener in the chosen language (Automatic: the language used last). The finished text can differ, because the full listening (and Whisper when it is on) runs after you let go.
- Guide: pill part gets lines for live words, Undo, drag with Put back, and the space; signs "Undo in the pill" and "Grey words in the pill"; What's new 0.5.
- 0.16.1: pill after a dictation: text column is `maxWidth: 230` (was a fixed 230) so a short text leaves no empty gap before Undo/Fix; pill background `Color(white: 0.2)` (was 0.11). No rule change.
- 0.16.2 (freeze fix, his report 7 Dec: "the complete computer freezes", reset twice): `Dictation.level` (20 updates/s from `Recorder`'s 0.05 s meter) moved out of `Dictation` into `LevelMeter` (`dictation.meter`). Rule: nothing that changes more than a few times a second may be @Published on an object the menu-bar label or a whole screen observes. `MenuBarIcon` images are drawn once and cached. The pill follows `meter` through a 125 ms throttle (≤ 8 redraws/s, only while listening); `PillWindow.show` calls `setFrame` only when the frame changed, `orderFrontRegardless` only when hidden. iOS: `LevelRing` is the only view that follows the level. `FileWatcher.queryUpdated` coalesces to one look per second and calls `startDownloadingUbiquitousItem` only when the file is not `.current` (before: a synchronous iCloud call + two full reads on every progress report). Measured before the fix (his log, 7 Dec 09:04–09:18 and 10:11–10:19): 250–500 menu-bar scene updates per minute while dictating, then WindowServer "failed to act on a ping" rising to 168/min before the hard reset.

## 0.17 (9 December 2026)
Microphone card and sound check (his ask: "a mic test, like AMS Mic Check").
- Why: before 0.17, Dictation used its own microphone choice (by default the Mac's own), while AMS Mic Check shows the Mac's general choice, so Mic Check could look fine while Dictation heard nothing. Now the test uses the exact microphone Dictation uses.
- Place: new card "Microphone" (orange heading) on the Dictate page, above "Or dictate here". Mac and iPhone/iPad.
- Mac: the card lists every microphone on the Mac, plus a first row "As in the Mac's Sound settings" with the name it uses now. A tick (checkmark) marks the one Dictation listens with; tapping a row chooses it. The choice is the same one as in Settings. Before: Settings had a menu with 2 options (Mac's own / As in Sound settings); now Settings shows the same list of every microphone plus "As in Sound settings". The Mac's own microphone stays the default. A line says headsets like AirPods need about 3 seconds to switch on, so the first words can be lost. (removed in 0.20)
- iPhone/iPad: the card shows "Speaks into: <name of the microphone in use>"; no list.
- Button "Sound check, 2 seconds" (green, full colour): records 2 seconds with the chosen microphone while a bar moves with the voice, plays the recording back through the speakers or headphones, then shows the verdict. While it runs the button reads "Stop" and stops it. Nothing is kept: the recording is removed right after.
- Verdicts (by the loudest moment): "Heard you clearly" (green tick) when loud enough; "Very quiet — speak closer to the microphone" (orange) under -45 dB; "No sound — is the microphone muted, or the wrong one?" (red cross) under -70 dB, the same limit dictation already uses for its "No sound" message.
- The sound check cannot run while dictating: it says "Finish dictating first".
- Guide (`Guide.swift`): version 0.17, date 9 December 2026; How it works gets the part "Microphone" (picture name `guide-mic`, to be taken) and the Mac part's microphone line points to it; Signs gets the tick by a microphone and the three verdict marks; What's new 0.17.


## 0.17.1 (9 December 2026)
- Dictate page fits one window (860 × 600 points) without scrolling: page spacing 10 (was 14), padding 12; mic button 52 pt (was 76); text box fixed 40 pt (was min 130); Copy and Share moved onto the mic row (natural width); "In any app" card spacing 4, the pill caption merged into the second line; the "Everything happens on this device" line removed from the page (still in How it works).
- Microphone card sits below "Or dictate here"; sound check button sits right of the result line (`fixedSize`); list rows padding 1.
- `MicList(withNote:)`: the AirPods note shows in Settings only.
- `MicVolumeRow` (Mac): slider 0–100 % = `kAudioDevicePropertyVolumeScalar`, input scope, of the device `Recorder.device()` resolves (main element, else channels 1–2, only when settable). Otherwise "This microphone sets its own volume." Re-read when the choice changes. `-sample` shows 60 %.

## 0.18 (9 December 2026)
Fix a word asks before it teaches an everyday word; the pill says what was learned; My words counts its fixes. Mac only for the fix window and pill; the counts show on every device.
- Why: before 0.18 every fix went into My words, so a one-time slip (for example "there" for "their") taught the app to replace every "there" later. Now an everyday word is only learned when you say "Always".
- Everyday word: when ALL the misheard (picked) words are ordinary dictionary words (the Mac's spell checker knows them, in the dictation's language), the Fix window shows the line "“there” is an everyday word" and a choice "Just this time" / "Always". "Just this time" is the default each time the window shows the choice.
- Just this time: only the text in the box you dictated into is corrected (same mending as 0.16.5); nothing is added to My words, no Heard as is written, no count changes. The pill says "Corrected".
- Always: learned as before 0.18: the right spelling goes into My words with the wrong one under Heard as (or the wrong one is added to the Heard as of a word already there); the text is corrected as well. The pill says "Corrected — learned <word>".
- Names and unusual words (any picked word the dictionary does not know, e.g. "Lindqvist") are learned at once, without the choice, as before; the pill says "Corrected — learned Lindqvist". A fix that only adds a typed word with nothing picked is unchanged.
- Pill note: "Corrected — learned <word>" (was "Corrected"); "Corrected" alone when only this time; "Added" (appending at the end), "Word saved. Your text was not found — change it by hand" unchanged. The line "Saved to My words: <words so far>" in the Fix window (`fixLast.saved`) and the pill note "Saved to My words: <word>" are unchanged.
- Use counter: each My words entry keeps a number of fixes, shown under the word as "Fixed N times" ("Fixed 1 time" for one). It counts dictations a word fixed, counted from 0.18 on; entries from before start at 0 (not worked out backwards). When a "heard as" spelling is replaced by the right word, that counts once per dictation, even when it was replaced several times in the same text.
- Storage: the counter lives with the word in the My words list; entries saved without it read as 0.
- Guide: version 0.18, 9 December 2026; How it works parts Fix a word (choice, pill note) and My words (counts); Signs: nothing added (the count is words, no new mark); What's new 0.18.
- Not changed: iPhone and iPad dictation, the pill's other states, keys (⌃⌥Ä Fix, ⌃⌥Z Undo).

## 0.18.1 (9 December 2026)
- The `fixed` count no longer sets `changed`; `mergeWords` keeps the newest record and the higher `fixed` of both sides (data test `FixCountMergeTests`).
- "Always" resets to "Just this time" on every new pick and every new dictation.
- Just this time with an unchangeable word: pill note "Could not change that word — change it by hand".

## 0.18.2 (11 December 2026)
- Mac: live words in the pill showed nothing while speaking; they came only after the key was released (from the finished listening). Cause: since a recent macOS update every app must ask `AssetInventory` again for its language packs (`en-GB`, `sv-SE`, `de-DE`), even when the Mac already holds them. The app asked only in `Dictation.checkLanguages()` when the window opened, which on the Mac rarely happens, so the live preview found no ready pack and stayed empty.
- Fix: the app asks for its language packs at every start (Mac, not tied to the window opening), and the live preview asks by itself when its pack is not ready. The first dictation after a macOS update may take about 5 seconds before words show; later ones are quick.
- Language packs (see 0.1.1): the buttons "Get it" / "Get language pack" stay as before.
- Guide: version 0.18.2, 11 December 2026; What's new 0.18.2. How it works and Signs: nothing changed.
- Not changed: iPhone and iPad, the finished text, keys.

## 0.19 (11 December 2026)
Mac only: a separate small microphone pill while you dictate.
- Place: it floats just left of the existing pill, only while listening. The existing pill is unchanged.
- Sign: laptop = the Mac's own microphone, headphones = Bluetooth (AirPods), microphone = any other (USB, DJI receiver). Dark grey like the pill, white sign.
- Name: for the first 1.5 seconds it also shows the microphone's short name (for example "MacBook Pro mic"), then shrinks to a round sign only.
- Not your pick: when the app listens with a different microphone than the one you picked (yours is not connected), the small pill is orange and keeps its name with "— not your pick".
- Click: the small pill opens a short list of the Mac's microphones, each with its sign and a tick on the one in use. Clicking one switches to it.
- The list says at the top "Microphone — from the next dictation": the switch applies from the next dictation, not the running one.
- Not changed: Settings › Microphone and the Microphone card on the Dictate page. iPhone and iPad.
- Guide: version 0.19, 11 December 2026; How it works parts The pill and Microphone (2 lines each); Signs "Small round pill left of the pill" and "Orange microphone pill" (the orange pill means the picked microphone is missing, like the orange dot "Something is missing"); What's new 0.19.

## 0.19.1 (11 December 2026)
- Microphone pill see-through: background `Color(white: 0.2)` at 50 % (orange-brown at 75 %); the sign and text stay solid. Not tied to Settings › Pill see-through.
- Its list: header "Switch microphone — from the next dictation", the microphones, a separator, then "Sound check… (opens after this dictation)" (`MicMenuTarget.soundCheck` → `.micCheckWanted`). MacController opens the page Dictate (router `.dictate` + `.openMainWindow`) at once when no pill shows, else when the pill goes away (`micCheckWanted`), so the keyboard never leaves the app the text is typed into.

## 0.19.2 (11 December 2026)
- Mac recording: `AVCaptureAudioFileOutput` removed. It started before the session ran and wrote ~0.002 s (measured), so the sound check played silence and the full listening often got an empty file (the 0.15.2 live-words fallback hid it). `Recorder` now writes every `AVCaptureAudioDataOutput` buffer itself into an `AVAudioFile` (CAF, the microphone's own format, e.g. 48 kHz Float32) on the sound queue; `stop()` stops the session, then closes the file on that queue. No file when no buffer came. Level from the data output's connection. Measured: 2.016 s for 2 s; a spoken sentence through the Mac speakers was heard by Apple's listener from the file.
- Microphone pill list: "Sound check, 2 seconds — runs after this dictation" sets `MicTest.startWhenShown`; MacController opens the page Dictate and posts `.micCheckRun`; the Microphone card starts the check (on appear or on that notice).

## 0.19.3 (11 December 2026)
- Microphone pill: no name phase at the start (the 1.5-second name and its timer are gone); sign only from the start. Round 22 pt (was 32), sign 12 pt semibold (was 17), 4 pt left of the pill (was 6). Not your pick: orange-brown capsule with the name in caption type, 7 pt side padding (was callout, 10).

## 0.20 (11 December 2026)
Mac only. Build 52.
- Start-up check (`Dictation` health check): at every start, and again every few seconds, it checks 5 things: microphone permission, a microphone found, Input Monitoring (keys), Accessibility (typing), and that the chosen language(s) are ready on this Mac.
- Missing something: the menu-bar mark (microphone with a small D) gets a small orange dot at its top right. The menu under the mark starts with an orange line "Needs a look: <what>", for example "Needs a look: German is not on this Mac yet". Clicking it opens Settings.
- Before: a missing thing was found only in the middle of a dictation. The 12-second pill note at start stays.
- Microphone list: the row "As in the Mac's Sound settings" is removed (Dictate page Microphone card, Settings › Microphone). Reason: it picked up AirPods, which start late and lose the first words. The stored choice `system` is read as `builtIn`; the setting `microphone` therefore only has the meaning "the Mac's own microphone" plus a named microphone. The list shows only real microphones, a tick on the one in use; the microphone pill shows it.
- Pill: dragging removed; Settings › Dictating › Pill place with the button "Put back" removed. The pill always sits at the bottom, its middle a quarter of the screen in from the left, 14 points up. The defaults `pillPlaceX` and `pillPlaceY` are removed at start, so a place saved by an old drag is forgotten.
- Never stuck, listening: it stops by itself after 300 seconds (5 minutes), also when locked on, and the text is typed as usual. Pill note: "Typed in — stopped after 5 minutes".
- Never stuck, writing: "Writing…" is capped at 15 seconds plus recording length / 4 (a 60 s recording: 30 s). Past the cap the app stops waiting and types the live words the pill showed, with the pill note "Took too long — typed the words seen while you spoke". With no live words the note is "Took too long — please try again". Before: the pill could stay on Writing… for a long time.
- Core-path check: `Tools/core-check.sh`, run by `Tools/release.sh` for mac, records 2 seconds with the app's real recorder and fails the release unless more than 1.5 seconds were kept. It would have caught the 0.19.2 bug (0.002 s kept).
- Guide: version 0.20, 11 December 2026; What's new 0.20; How it works parts What it is (orange dot, menu line, check), The pill (fixed place, 5-minute stop, Writing… limit) and Microphone (real microphones only); Signs: "Orange dot at the top right of the menu-bar mark".
- Not changed: iPhone and iPad, the finished text, keys.


## 0.20.1 (53) — 11 Dec 2026
- Mac microphone pill (`MicPillView`): always sign + `MicPick.shortName` (his ask: "small, with text", not the 0.19.3 sign-only round pill). Height 22 pt, sign 12 pt semibold, name `.caption` medium, horizontal padding 7, gap 4 pt to the pill, background white 0.2 at 50 % (orange-brown 75 % when not his pick). The `wide` flag is unused.
- Mac page Dictate: at the very top, the start-up check's lines (`MacController.needsALook`) as orange `exclamationmark.circle.fill` labels "Needs a look: <line>" (identifier `dictate.needsALook`; launch word `-needsALook` shows an invented line for pictures). The existing permission rows (Allow) and language row (Get it) stay below.
- Page button limits (all devices): `Dictation.start(style:app:stopsBySelf:)` stops after `StuckLimit.listening` (300 s) and hands the text to the page; `Dictation.finishWithinLimit` races `finish` against `StuckLimit.writing(seconds:)` (15 + length/4) via `withTimeLimit`; on time-out `abandonFinish()` and phase `.failed("Took too long — please try again")`. `Dictation.listenStartedAt` is set at each start. The keyboard session (iPhone) is unchanged.


## 0.20.2 (54) — 11 Dec 2026
- His find: the microphone pill's Sound check "doesn't work or the delay is far too long" (it waited for the dictation + the 6-s done pill, then opened the main window via `openMicCheck`).
- Now `.micCheckWanted` → `MacController.soundCheckInPill()`: cancels a running/pending dictation (limit timer, live words, `gesture.timeUp()`, `dictation.cancel()`), then after 0.15 s starts the controller's own `MicTest` (`soundCheck`). Its `phase` drives the pill: `PillState.check(.recording)` (LevelBars following `soundCheck.level` + "Sound check — say something (2 s)"), `.check(.playing)` (blue `speaker.wave.2.fill` + "Playing it back…"), `.check(.verdict(v))` for 5 s (`MicCard.symbol/tint` + `v.words`); failed → note 5 s. No window opens. `beginListening` stops a running check.
- Menu line: "Sound check now, 2 seconds — stops this dictation". Picture words `-pillDemo:check|checkdone`.

## 0.24 (58) — 24 Dec 2026
- His two asks (a screenshot of My words on the Mac): "add a search field" and "permit the escape button to close the window".
- **Search on My words** (Mac, iPhone, iPad; `WordsScreen.searchField`): one row under Add word — magnifying glass in the part's colour, plain `TextField` "Search words" (id `wordsList.search`, no autocorrection, no automatic capitals on iPhone), a grey `xmark.circle.fill` button "Clear search" (id `wordsList.search.clear`) only while the field holds text. Shown only when there is at least one word.
- Rule `WordSearch.matches(words, typed)` (Core): the typed text is trimmed; empty = every word; otherwise a word stays when its text or one of its Heard as spellings contains the typed text, ignoring capitals, accents and width (`folding`). The order of the list is kept. Nothing is stored: searching never changes a word or the file.
- No match: the list shows "No word matches “…”." (id `wordsList.noMatch`). The line "No words yet…" moved from an overlay on the grey footnote to an overlay on the list.
- The typed text lives in `WordSearchBox` (`AppModel.search`, its own `ObservableObject`, so typing does not redraw the menu-bar menu, which watches the Router). `RootView` empties it when the part changes away from My words and when the window closes (`onChange(of: router.part)`, `onDisappear`), so coming back always shows the whole list. Not in the page's own `onDisappear`: on the Mac that also ran once while the window was built.
- **Escape closes the big window** (Mac; `EscapeCloses`, installed in `applicationDidFinishLaunching`): a local key monitor for key code 53 without ⌘ ⌥ ⌃ ⇧. Rule `EscapeKey.action(bigWindow:formOpen:composing:dictating:searching:)` (Core): not the big window, a pop-up form attached, a half-typed letter (marked text), or a dictation that listens or writes (`Dictation.phase` .listening / .working — there Escape cancels the dictation through `KeyGesture`, and the on-page recording must not lose its window) → the key passes on untouched; My words with text in the search field → the field is emptied; otherwise → `performClose` on the window, then `NSApp.hide` so the keyboard returns to the app before (not while another titled window or any panel of the app is visible: a small window, or the pill with its Undo and Fix buttons). A repeating (held) key does nothing more.
- The big window = the `Window` scene with id "main" (`NSWindow.identifier` starts with "main"), never an `NSPanel` or a sheet. The small windows (Add word, Fix last dictation) and all sheets keep their own `.cancelAction` buttons.
- Text typed into the box on the Dictate page is view state and goes when the window closes, by Escape as by the red button (as before); dictated texts are in Texts.
- Launch words for checks: `-search:<letters>` fills the search field at start; `-pressEscape:<n>` posts Escape to the big window n times, 1.5 s apart, and writes the window, search and hidden state to standard error (`open --stderr <file>`).
- Second reviewer, fixed before release: Escape during a dictation no longer closes the window; the app is not hidden while the pill shows; a saved word the search would hide empties the search (`WordsScreen.onChange(of: editing)`); the sorted word list is read once per redraw; a curly apostrophe matches a straight one.
- Second look at the fixes, also fixed: the key watcher (`KeyTap`, listen-only) can end the dictation before the window's monitor sees the same Escape, so `MacController.escapeStoppedAt` stamps that press and the monitor treats 0.5 s after it as still dictating; the search field stays while it holds text even when the last word is removed.
- Data tests: `WordSearchTests` (search rule; Escape rule). No screen test added (no new screen).
- How it works and Signs in this app are not updated (paused until 31 Dec 2026); owed then: one line on the search in the part My words and Short phrases, the magnifying glass and grey cross in Signs, Escape in the Mac part.

## 0.25 (59) — 25 Dec 2026
- His pick of the ideas after 0.24: the same search field on Texts and Short phrases (Mac, iPhone, iPad).
- `SearchField` and `NoMatchLine` (SearchField.swift) are shared by the three pages; ids `<list>.search`, `<list>.search.clear`, `<list>.noMatch` with list = `wordsList`, `textsList`, `phrasesList`. The magnifying glass has the page's colour. The field shows when the list holds something or the field holds text.
- `WordSearchBox` is now `SearchBox`: one typed text for all pages, emptied by `RootView` at every change of part and when the window closes.
- Rules (Core, `WordSearch.matches`): texts = the text or the app's name; phrases = the short name or the whole text; words as in 0.24. Same folding (capitals, accents, width, curly apostrophe), order kept.
- Texts: "Search texts" stands above the list; day headings only for days with a match. "Remove all" still removes every text; its question then says "All N texts go, not only the ones the search shows." It stays enabled when nothing matches.
- Short phrases: "Search phrases" under Add phrase; a saved phrase the search would hide empties the search.
- Escape (Mac): first press empties the field on all three pages.
- Data test: `testSearchFindsTextsAndPhrases`. How it works and Signs are owed after 31 Dec (with those of 0.24).

## 0.26 (60) — 25 Dec 2026
- His pick: a count to the right of the search field on My words, Texts and Short phrases (all devices). Rule `WordSearch.count(shown:of:typed:one:)` (Core): empty field (or only spaces) = "41 words"; otherwise "3 of 41 words"; "1 word" / "0 of 1 text" in the singular. The total is the live (not removed) items.
- Look: subheadline, secondary, even-width digits, one line, never shortened (the field gives way; at accessibility text sizes the count stands under the field, by `AnyLayout`, so the field keeps the keyboard); id `<list>.count`; hidden when the list is empty. `SearchField` now takes `one`, `shown`, `total`; the prompt is "Search <one>s".
- Data test: `testCountBesideTheField`.
