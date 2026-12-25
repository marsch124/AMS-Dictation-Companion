import SwiftUI
import DictationCore

/// "Short phrases": say a short name, get a long text.
struct PhrasesScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject private var search: SearchBox
    @State private var editing: Phrase?

    private var colour: Color { Part.phrases.colour }

    var body: some View {
        let all = store.library.livePhrases
        let shown = WordSearch.matches(all, search.text)
        return VStack(spacing: 8) {
            Button {
                editing = Phrase(name: "", text: "")
            } label: {
                Label("Add phrase", systemImage: "plus").frame(maxWidth: .infinity)
            }
            .buttonStyle(MainButtonStyle(colour: colour))
            .accessibilityIdentifier("addPhrase")
            .padding(.horizontal, 12)
            .padding(.top, 8)

            // 0.25: as on My words; also while it holds text, so it never vanishes full.
            if !all.isEmpty || !search.text.isEmpty { SearchField(one: "phrase", colour: colour, list: "phrasesList", shown: shown.count, total: all.count) }

            List {
                ForEach(shown) { phrase in
                    Button { editing = phrase } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(phrase.name).font(.body.weight(.semibold)).foregroundStyle(.primary)
                            Text(phrase.text.components(separatedBy: .newlines).first ?? "")
                                .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .accessibilityIdentifier("phrasesList")
            .overlay {
                if all.isEmpty {
                    Text("No phrases yet. Say a short name, get a long text — for example “my address”.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).padding(24)
                } else if shown.isEmpty {
                    NoMatchLine(what: "phrase", list: "phrasesList")
                }
            }
        }
        .navigationTitle(Part.phrases.title)
        .sheet(item: $editing) { phrase in
            PhraseEditor(phrase: phrase).environmentObject(store)
        }
        // As on My words: a phrase just saved that the search would hide empties the search.
        .onChange(of: editing) { before, now in
            guard now == nil, let before, !search.text.isEmpty,
                  let saved = store.library.livePhrases.first(where: { $0.id == before.id }),
                  WordSearch.matches([saved], search.text).isEmpty else { return }
            search.text = ""
        }
    }
}

struct PhraseEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let original: Phrase
    @State private var name: String
    @State private var text: String

    init(phrase: Phrase) {
        original = phrase
        _name = State(initialValue: phrase.name)
        _text = State(initialValue: phrase.text)
    }

    private var isExisting: Bool { store.library.phrases.contains { $0.id == original.id && !$0.removed } }
    private var colour: Color { Part.phrases.colour }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        var phrase = original
        phrase.name = cleanName
        phrase.text = text
        store.save(phrase)
        dismiss()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PartHeading(text: isExisting ? "Edit phrase" : "New phrase", colour: colour)
            VStack(alignment: .leading, spacing: 3) {
                Text("What you say").font(.caption).foregroundStyle(.secondary)
                TextField("A short name, for example “my address”", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("phraseEditor.name")
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("What it writes").font(.caption).foregroundStyle(.secondary)
                TextEditor(text: $text)
                    .font(.body)
                    .frame(minHeight: 110)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.35)))
                    .accessibilityIdentifier("phraseEditor.text")
            }
            if isExisting {
                Button("Remove", role: .destructive) {
                    store.remove(original)
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
                .font(.subheadline)
                .accessibilityIdentifier("phraseEditor.remove")
            }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Button { dismiss() } label: { Text("Cancel").frame(maxWidth: .infinity) }
                    .buttonStyle(SideButtonStyle(colour: colour))
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("phraseEditor.cancel")
                Button { save() } label: { Text("Save").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle(colour: colour))
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("phraseEditor.save")
            }
        }
        .padding(14)
        .macSheetSize(width: 460, height: 420)
        #if os(iOS)
        .presentationDetents([.large])
        #endif
    }
}
