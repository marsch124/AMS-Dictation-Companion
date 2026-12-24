import SwiftUI
import DictationCore

/// "My words": names and special words that must be spelled exactly right.
struct WordsScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject private var search: WordSearchBox
    @State private var editing: Word?

    private var colour: Color { Part.words.colour }

    /// 0.24: a field to find a word, by itself or by what it was heard as. Only when there are words.
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(colour)
            TextField("Search words", text: $search.text)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                #endif
                .accessibilityIdentifier("wordsList.search")
            if !search.text.isEmpty {
                Button { search.text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier("wordsList.search.clear")
            }
        }
        .font(.body)
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 12)
    }

    var body: some View {
        // The sorted list once per redraw, not once per use: it is sorted anew each time it is asked for.
        let all = store.library.liveWords
        let shown = WordSearch.matches(all, search.text)
        return VStack(spacing: 8) {
            Button {
                editing = Word(text: "")
            } label: {
                Label("Add word", systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(MainButtonStyle(colour: colour))
            .accessibilityIdentifier("addWord")
            .padding(.horizontal, 12)
            .padding(.top, 8)

            // Also while it holds text: the last word can be removed during a search, and the field must not vanish full.
            if !all.isEmpty || !search.text.isEmpty { searchField }

            List {
                ForEach(shown) { word in
                    Button { editing = word } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(word.text).font(.body).foregroundStyle(.primary)
                            if !word.heardAs.isEmpty {
                                Text("Heard as: " + word.heardAs.joined(separator: ", "))
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            if word.fixed > 0 {
                                Text(word.fixed == 1 ? "Fixed 1 time" : "Fixed \(word.fixed) times")
                                    .font(.caption).foregroundStyle(Part.words.colour)
                                    .accessibilityIdentifier("wordsList.fixed")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .accessibilityIdentifier("wordsList")
            // 0.24: the two "nothing here" lines sit in the middle of the list (before, the first lay over the grey line below).
            .overlay {
                if all.isEmpty {
                    Text("No words yet. Add names and special words it must spell right.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).padding(24)
                } else if shown.isEmpty {
                    Text("No word matches \u{201C}\(search.text.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).padding(24)
                        .accessibilityIdentifier("wordsList.noMatch")
                }
            }
            Text("The listening learns these words from your next dictation on.")
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.bottom, 6)
        }
        .navigationTitle(Part.words.title)
        // (The search is emptied in RootView when the page is left or the window closes.)
        .sheet(item: $editing) { word in
            WordEditor(word: word).environmentObject(store)
        }
        // A word just added or changed that the search would hide: the search is emptied, so it is seen in the list
        // (otherwise it looks as if Save did nothing).
        .onChange(of: editing) { before, now in
            guard now == nil, let before, !search.text.isEmpty,
                  let saved = store.library.liveWords.first(where: { $0.id == before.id }),
                  WordSearch.matches([saved], search.text).isEmpty else { return }
            search.text = ""
        }
    }
}

struct WordEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let original: Word
    /// The Mac sheet's height; the small "Add word" window from the menu bar is lower (0.3).
    var sheetHeight: CGFloat = 360
    /// Closes the small Add word panel (0.3.2); nil = a sheet, closed the SwiftUI way.
    var onClose: (() -> Void)?
    @State private var text: String
    @State private var heardAs: String

    init(word: Word, sheetHeight: CGFloat = 360, onClose: (() -> Void)? = nil) {
        original = word
        self.sheetHeight = sheetHeight
        self.onClose = onClose
        _text = State(initialValue: word.text)
        _heardAs = State(initialValue: word.heardAs.joined(separator: ", "))
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    private var isExisting: Bool { store.library.words.contains { $0.id == original.id && !$0.removed } }
    private var colour: Color { Part.words.colour }

    private func save() {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var word = original
        word.text = clean
        word.heardAs = heardAs.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        store.save(word)
        close()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PartHeading(text: isExisting ? "Edit word" : "New word", colour: colour)
            VStack(alignment: .leading, spacing: 3) {
                Text("Word").font(.caption).foregroundStyle(.secondary)
                TextField("Spelled exactly as it should be written", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("wordEditor.word")
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Heard as (optional)").font(.caption).foregroundStyle(.secondary)
                TextField("Several spellings, separated by commas", text: $heardAs)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("wordEditor.heardAs")
                Text("What the listening writes by mistake, for example “lind quist”.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if isExisting {
                Button("Remove", role: .destructive) {
                    store.remove(original)
                    close()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
                .font(.subheadline)
                .accessibilityIdentifier("wordEditor.remove")
            }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Button { close() } label: { Text("Cancel").frame(maxWidth: .infinity) }
                    .buttonStyle(SideButtonStyle(colour: colour))
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("wordEditor.cancel")
                Button { save() } label: { Text("Save").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle(colour: colour))
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("wordEditor.save")
            }
        }
        .padding(14)
        .macSheetSize(height: sheetHeight)
        #if os(iOS)
        .presentationDetents([.medium, .large])
        #endif
    }
}
