#if os(macOS)
import SwiftUI
import AppKit
import DictationCore

// The two small windows (0.3): Add word… and Fix last dictation…. They float above the app you are in, so you never
// have to open the big window to teach the app a word. Since 0.3.2 they are AppKit panels (`SmallPanels`), so the
// pill's "Fix a word" button can open them too — the menu-bar icon may be hidden behind the notch.

extension Notification.Name {
    /// 0.7: a word was saved in one of the small windows; the pill says so.
    static let wordSavedFromPanel = Notification.Name("amsWordSavedFromPanel")
}

/// "Add word…": the same editor as on the My words page, in its own small window.
struct AddWordWindow: View {
    @EnvironmentObject private var store: Store
    @State private var word = Word(text: "")
    var close: () -> Void

    var body: some View {
        WordEditor(word: word, sheetHeight: 250, onClose: {
            if let saved = store.library.liveWords.first(where: { $0.id == word.id }) {
                NotificationCenter.default.post(name: .wordSavedFromPanel, object: saved.text)
            }
            close()
        })
            .environmentObject(store)
            .frame(width: 440, height: 250)
            .accessibilityIdentifier("addWordWindow")
    }
}

/// "Fix last dictation…": the last text as clickable words. Pick what was heard wrong, type the right spelling,
/// Save — the right spelling goes into My words with the wrong one under "Heard as".
struct FixLastWindow: View {
    @EnvironmentObject private var store: Store
    var close: () -> Void
    /// 0.11: a word tapped in the pill comes picked already.
    var pick: Int? = nil
    var addWord: () -> Void = {}
    @State private var selected: Set<Int> = []
    @State private var right = ""
    /// 0.16: with a word picked: change it, or add words before / after it.
    enum Fit: String, CaseIterable { case change = "Change it", before = "Add before it", after = "Add after it" }
    @State private var fit: Fit = .change
    /// 0.18: for an everyday word: false = just this time (only the text is changed), true = always (My words).
    @State private var always = false
    /// 0.12: the window stays open after Save for a second word; these are the words saved so far.
    @State private var saved: [String] = []
    @FocusState private var typing: Bool

    private let colour = Part.words.colour
    private static let tints: [Color] = [.blue, .purple, .pink, .green, .indigo]
    private var last: TextEntry? { store.library.liveTexts.first }
    private var tokens: [String] { WordLearning.tokens(last?.text ?? "") }
    private var misheard: String { WordLearning.misheard(tokens: tokens, selected: selected) }
    private var canSave: Bool {
        guard !right.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        // Adding next to a word changes the typed text only, so it needs the text to be reachable.
        if onlyThisTime { return AppModel.shared.mac.canFixTyped }
        return fit == .change || selected.isEmpty || AppModel.shared.mac.canFixTyped
    }
    private var inserting: Bool { !selected.isEmpty && fit != .change }
    /// 0.18: the picked words are everyday words, so Save asks "Just this time" or "Always".
    private var everyday: Bool {
        !selected.isEmpty && fit == .change
            && WordLearning.needsAsking(wrong: misheard) { SpellNote.isKnown($0, language: last?.language.localeID ?? "en-GB") }
    }
    private var onlyThisTime: Bool { everyday && !always }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // 0.9: no separate "Add a word" button — Save without a picked word does the same (a new word, nothing under Heard as).
            if !saved.isEmpty {
                Label("Saved to My words: " + saved.joined(separator: ", "), systemImage: "checkmark.circle")
                    .font(.caption).foregroundStyle(.green)
                    .accessibilityIdentifier("fixLast.saved")
            }
            if last == nil {
                Text("Nothing dictated yet. You can still add a word below.")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("fixLast.nothing")
            } else {
                Text(saved.isEmpty ? "Click the words it got wrong." : "Saved. Click another word, or press Done.")
                    .font(.subheadline.weight(.medium)).foregroundStyle(colour)
                WordFlow(spacing: 4) {
                    ForEach(Array(tokens.enumerated()), id: \.offset) { index, token in
                        Button(token) { toggle(index) }
                            .buttonStyle(WordChipStyle(selected: selected.contains(index), colour: colour, tint: Self.tints[index % Self.tints.count]))
                            .accessibilityIdentifier("fixLast.word.\(index)")
                    }
                }
                .accessibilityIdentifier("fixLast.words")
                if !selected.isEmpty {
                    Picker("", selection: $fit) {
                        ForEach(Fit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden()
                    .accessibilityIdentifier("fixLast.fit")
                    .onChange(of: fit) { _, _ in right = fit == .change ? misheard : "" }
                }
                if !inserting {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Heard as").font(.caption.weight(.medium)).foregroundStyle(.purple)
                    Text(misheard.isEmpty ? "— (nothing picked: a new word)" : misheard)
                        .accessibilityIdentifier("fixLast.heard")
                }
                }
                if everyday {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("“\(misheard)” is an everyday word. Learn it?")
                            .font(.caption.weight(.medium)).foregroundStyle(.orange)
                        Picker("", selection: $always) {
                            Text("Just this time").tag(false)
                            Text("Always").tag(true)
                        }
                        .pickerStyle(.segmented).labelsHidden()
                        .accessibilityIdentifier("fixLast.always")
                        Text(always ? "Every “\(misheard)” you dictate becomes what you type — even where it was right."
                                    : "Only this text is corrected. Nothing goes into My words.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("fixLast.everyday")
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Right spelling").font(.caption.weight(.medium)).foregroundStyle(.green)
                TextField("How it should be written", text: $right)
                    .textFieldStyle(.roundedBorder)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.green.opacity(0.6), lineWidth: 1))
                    .focused($typing)
                    .onSubmit { if canSave { save() } }
                    .accessibilityIdentifier("fixLast.right")
                SpellNote(text: right, language: last?.language.localeID ?? "en-GB") { right = $0 }
                Text(inserting
                     ? "Enter adds what you type \(fit == .before ? "before" : "after") the picked word in the box you dictated into. It is not added to My words."
                     : appendsText
                     ? "Nothing picked: Enter adds what you type to the end of the text you dictated. Pick a word first to change that word instead."
                     : mendsText
                     ? "Save changes the word in the box you dictated into, and adds it to My words so the mistake is fixed from your next dictation on."
                     : !selected.isEmpty ? "The text you typed stays as it is (you typed on after it, or dictated again). Save only teaches My words, so the mistake is fixed from your next dictation on."
                     : "It goes into My words. With a word picked, the mistake is fixed from your next dictation on; with none picked, a name or word you type is just added.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                Button { close() } label: { Text(saved.isEmpty ? "Cancel" : "Done").frame(maxWidth: .infinity) }
                    .buttonStyle(SideButtonStyle(colour: colour))
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("fixLast.cancel")
                Button { save() } label: { Text("Save").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle(colour: colour))
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
                    .accessibilityIdentifier("fixLast.save")
            }
        }
        .padding(14)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: last?.id) { _, _ in selected = []; right = ""; always = false }
        .onAppear {
            if let pick, tokens.indices.contains(pick) { selected = [pick] }
            // Pictures: `-fixDemo` shows a word already picked and the right spelling typed (invented sample text).
            if Launch.args.contains("-fixDemo"), let index = tokens.firstIndex(where: { $0.hasPrefix("Sam") }) {
                selected = [index]
                right = "Sami"
            }
        }
    }

    private func toggle(_ index: Int) {
        always = false   // 0.18: every new pick starts on "Just this time"
        if selected.contains(index) { selected.remove(index) } else { selected.insert(index) }
        if selected.isEmpty { fit = .change }
        right = fit == .change ? misheard : ""
        typing = !selected.isEmpty
    }

    /// 0.13: the typed text can be mended in place (nothing typed elsewhere since the dictation).
    private var mendsText: Bool { !selected.isEmpty && AppModel.shared.mac.canFixTyped }

    /// 0.15.5: no word picked + the text can still be reached → what you typed is added to the end of the dictated text.
    private var appendsText: Bool { selected.isEmpty && AppModel.shared.mac.canFixTyped }

    private func save() {
        if inserting {
            if let text = WordLearning.inserted(text: last?.text ?? "", selected: selected, after: fit == .after, extra: right) {
                AppModel.shared.mac.fixTyped(newText: text)
                close()
            }
            return
        }
        if appendsText {
            let extra = right.trimmingCharacters(in: .whitespacesAndNewlines)
            if !extra.isEmpty {
                AppModel.shared.mac.appendTyped(extra)
                close()
                return
            }
        }
        if onlyThisTime {
            if let mended = WordLearning.corrected(text: last?.text ?? "", selected: selected, right: right) {
                AppModel.shared.mac.fixTyped(newText: mended)
                close()
            } else {
                AppModel.shared.mac.showFor(5, .note("Could not change that word — change it by hand"))
            }
            return
        }
        guard let word = WordLearning.learn(wrong: misheard, right: right, words: store.library.liveWords) else { return }
        // 0.13: with a word picked, the text you just typed is corrected too (the window closes so you are back in your app).
        let mended = mendsText ? WordLearning.corrected(text: last?.text ?? "", selected: selected, right: right) : nil
        store.save(word)
        NotificationCenter.default.post(name: .wordSavedFromPanel, object: word.text)
        if let mended {
            AppModel.shared.mac.fixTyped(newText: mended, learned: word.text)
            close()
            return
        }
        // 0.12: stay open for the next word.
        if !saved.contains(word.text) { saved.append(word.text) }
        selected = []
        right = ""
        always = false
        typing = false
    }
}

/// The dictionary check under "Right spelling" (0.6): the Mac's own dictionary says whether the typed word is
/// spelled right, and offers up to four spellings to tap. A name the dictionary does not know can still be saved.
struct SpellNote: View {
    /// 0.18: true when the Mac's dictionary knows this one word.
    static func isKnown(_ word: String, language: String) -> Bool {
        let checker = NSSpellChecker.shared
        let lang = checker.availableLanguages.first { $0.hasPrefix(String(language.prefix(2))) } ?? language
        return checker.checkSpelling(of: word, startingAt: 0, language: lang, wrap: false, inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
    }
    var text: String
    var language: String
    var pick: (String) -> Void

    private var result: (unknown: [String], guesses: [String])? {
        let word = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return nil }
        let checker = NSSpellChecker.shared
        let lang = checker.availableLanguages.first { $0.hasPrefix(String(language.prefix(2))) } ?? language
        var unknown: [String] = [], guesses: [String] = []
        let ns = word as NSString
        for part in word.split(whereSeparator: { $0.isWhitespace }).map(String.init) {
            let r = checker.checkSpelling(of: part, startingAt: 0, language: lang, wrap: false, inSpellDocumentWithTag: 0, wordCount: nil)
            if r.location != NSNotFound {
                unknown.append(part)
                let found = checker.guesses(forWordRange: NSRange(location: 0, length: (part as NSString).length), in: part, language: lang, inSpellDocumentWithTag: 0) ?? []
                guesses += found.prefix(4)
            }
        }
        _ = ns
        return (unknown, Array(guesses.prefix(4)))
    }

    var body: some View {
        if let result {
            if result.unknown.isEmpty {
                Label("In the dictionary", systemImage: "checkmark.circle")
                    .font(.caption).foregroundStyle(.green)
                    .accessibilityIdentifier("fixLast.spell.ok")
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Not in the dictionary — check the spelling", systemImage: "questionmark.circle")
                        .font(.caption).foregroundStyle(.orange)
                        .accessibilityIdentifier("fixLast.spell.unknown")
                    if !result.guesses.isEmpty {
                        HStack(spacing: 4) {
                            Text("Did you mean").font(.caption).foregroundStyle(.secondary)
                            ForEach(result.guesses, id: \.self) { guess in
                                Button(guess) { pick(guess) }
                                    .buttonStyle(WordChipStyle(selected: false, colour: Part.words.colour))
                                    .accessibilityIdentifier("fixLast.spell.guess")
                            }
                        }
                    }
                }
            }
        }
    }
}

/// One word in Fix last dictation: plain, or filled with the part's colour when it is picked.
struct WordChipStyle: ButtonStyle {
    var selected: Bool
    var colour: Color
    /// 0.8: an unpicked word has a light tint of its own (blue, purple, pink, green, indigo in turn) instead of grey.
    var tint: Color? = nil
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body)
            .padding(.horizontal, 6).padding(.vertical, 3)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(selected ? colour : (tint ?? Color.secondary).opacity(configuration.isPressed ? 0.35 : 0.18),
                        in: RoundedRectangle(cornerRadius: 6))
            .contentShape(RoundedRectangle(cornerRadius: 6))
    }
}

/// Lays the words out like a sentence: left to right, then on to the next line.
struct WordFlow: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 440
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += line + spacing; line = 0 }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            line = max(line, size.height)
        }
        return CGSize(width: min(width, widest), height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX { x = bounds.minX; y += line + spacing; line = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            line = max(line, size.height)
        }
    }
}
/// Opens the small windows as floating panels above the app you are in; closing one hands the keyboard back to it.
@MainActor
final class SmallPanels: NSObject, NSWindowDelegate {
    private var panel: NSPanel?
    private var replacing = false

    func showFix(store: Store, pick: Int? = nil) {
        show(title: "Fix last dictation") { close in
            FixLastWindow(close: close, pick: pick, addWord: { [weak self] in self?.showAddWord(store: store) }).environmentObject(store)
        }
    }

    func showAddWord(store: Store) {
        show(title: "Add word") { close in AddWordWindow(close: close).environmentObject(store) }
    }

    private func show<Content: View>(title: String, _ content: (@escaping () -> Void) -> Content) {
        replacing = true
        panel?.close()
        replacing = false
        let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        panel.title = title
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.delegate = self
        let host = NSHostingView(rootView: content({ [weak self] in self?.close() }).preferredColorScheme(Launch.scheme))
        panel.contentView = host
        panel.setContentSize(host.fittingSize)
        // In the middle of the screen the mouse is on.
        let mouse = NSEvent.mouseLocation
        if let area = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2, y: area.midY - panel.frame.height / 2 + 80))
        }
        self.panel = panel
        NSApplication.shared.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.close()
    }

    func windowWillClose(_ notification: Notification) {
        panel = nil
        // Back to the app you were writing in, unless the big window is open.
        let visible = NSApplication.shared.windows.contains { $0.isVisible && $0.frame.width > 600 && !($0 is NSPanel) }
        if !visible && !replacing { NSApplication.shared.hide(nil) }
    }
}
#endif
