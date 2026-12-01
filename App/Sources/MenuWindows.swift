#if os(macOS)
import SwiftUI
import AppKit
import DictationCore

// The two small windows (0.3): Add word… and Fix last dictation…. They float above the app you are in, so you never
// have to open the big window to teach the app a word. Since 0.3.2 they are AppKit panels (`SmallPanels`), so the
// pill's "Fix a word" button can open them too — the menu-bar icon may be hidden behind the notch.

/// "Add word…": the same editor as on the My words page, in its own small window.
struct AddWordWindow: View {
    @EnvironmentObject private var store: Store
    @State private var word = Word(text: "")
    var close: () -> Void

    var body: some View {
        WordEditor(word: word, sheetHeight: 250, onClose: close)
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
    @State private var selected: Set<Int> = []
    @State private var right = ""
    @FocusState private var typing: Bool

    private let colour = Part.words.colour
    private var last: TextEntry? { store.library.liveTexts.first }
    private var tokens: [String] { WordLearning.tokens(last?.text ?? "") }
    private var misheard: String { WordLearning.misheard(tokens: tokens, selected: selected) }
    private var canSave: Bool {
        !misheard.isEmpty && !right.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PartHeading(text: "Fix last dictation", colour: colour)
            if last == nil {
                Text("Nothing dictated yet.")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("fixLast.nothing")
            } else {
                Text("Click the words it got wrong.")
                    .font(.subheadline).foregroundStyle(.secondary)
                WordFlow(spacing: 4) {
                    ForEach(Array(tokens.enumerated()), id: \.offset) { index, token in
                        Button(token) { toggle(index) }
                            .buttonStyle(WordChipStyle(selected: selected.contains(index), colour: colour))
                            .accessibilityIdentifier("fixLast.word.\(index)")
                    }
                }
                .accessibilityIdentifier("fixLast.words")
                VStack(alignment: .leading, spacing: 3) {
                    Text("Heard as").font(.caption).foregroundStyle(.secondary)
                    Text(misheard.isEmpty ? "—" : misheard)
                        .accessibilityIdentifier("fixLast.heard")
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Right spelling").font(.caption).foregroundStyle(.secondary)
                    TextField("How it should be written", text: $right)
                        .textFieldStyle(.roundedBorder)
                        .focused($typing)
                        .onSubmit { if canSave { save() } }
                        .accessibilityIdentifier("fixLast.right")
                    Text("It goes into My words, and the mistake is fixed from your next dictation on.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 10) {
                Button { close() } label: { Text("Cancel").frame(maxWidth: .infinity) }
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
        .onAppear {
            // Pictures: `-fixDemo` shows a word already picked and the right spelling typed (invented sample text).
            if Launch.args.contains("-fixDemo"), let index = tokens.firstIndex(where: { $0.hasPrefix("Sam") }) {
                selected = [index]
                right = "Sami"
            }
        }
    }

    private func toggle(_ index: Int) {
        if selected.contains(index) { selected.remove(index) } else { selected.insert(index) }
        right = misheard
        typing = !selected.isEmpty
    }

    private func save() {
        guard let word = WordLearning.learn(wrong: misheard, right: right, words: store.library.liveWords) else { return }
        store.save(word)
        close()
    }
}

/// One word in Fix last dictation: plain, or filled with the part's colour when it is picked.
struct WordChipStyle: ButtonStyle {
    var selected: Bool
    var colour: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body)
            .padding(.horizontal, 6).padding(.vertical, 3)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(selected ? colour : Color.secondary.opacity(configuration.isPressed ? 0.25 : 0.12),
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

    func showFix(store: Store) {
        show(title: "Fix last dictation") { close in FixLastWindow(close: close).environmentObject(store) }
    }

    func showAddWord(store: Store) {
        show(title: "Add word") { close in AddWordWindow(close: close).environmentObject(store) }
    }

    private func show<Content: View>(title: String, _ content: (@escaping () -> Void) -> Content) {
        panel?.close()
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
        if !visible { NSApplication.shared.hide(nil) }
    }
}
#endif
