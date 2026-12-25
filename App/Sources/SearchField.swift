import SwiftUI
import DictationCore

/// 0.24 on My words, 0.25 also on Texts and Short phrases: the one search field, in the page's own colour.
struct SearchField: View {
    @EnvironmentObject private var search: SearchBox
    /// "word", "text" or "phrase": for "Search words" and "3 of 41 words".
    let one: String
    let colour: Color
    /// The list's identifier; the field is "<list>.search" and its cross "<list>.search.clear".
    let list: String
    /// How many the list shows, and how many there are.
    let shown: Int
    let total: Int
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // At the very large text sizes the count goes under the field: beside it the field had no room left.
        // One layout that changes, not two views: the field keeps the keyboard.
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                  : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            field
            // 0.26, his pick: the count beside the field.
            if total > 0 {
                Text(WordSearch.count(shown: shown, of: total, typed: search.text, one: one))
                    .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(textSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: !textSize.isAccessibilitySize, vertical: true)
                    .accessibilityIdentifier(list + ".count")
            }
        }
        .padding(.horizontal, 12)
    }

    private var field: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(colour)
            TextField("Search \(one)s", text: $search.text)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                #endif
                .accessibilityIdentifier(list + ".search")
            if !search.text.isEmpty {
                Button { search.text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier(list + ".search.clear")
            }
        }
        .font(.body)
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
    }
}

/// "No word matches “zzz”." in the middle of the list.
struct NoMatchLine: View {
    @EnvironmentObject private var search: SearchBox
    let what: String
    let list: String

    var body: some View {
        Text("No \(what) matches \u{201C}\(search.text.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}.")
            .font(.subheadline).foregroundStyle(.secondary)
            .lineLimit(3).multilineTextAlignment(.center).padding(24)
            .accessibilityIdentifier(list + ".noMatch")
    }
}
