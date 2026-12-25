import SwiftUI

/// 0.24 on My words, 0.25 also on Texts and Short phrases: the one search field, in the page's own colour.
struct SearchField: View {
    @EnvironmentObject private var search: SearchBox
    let prompt: String
    let colour: Color
    /// The list's identifier; the field is "<list>.search" and its cross "<list>.search.clear".
    let list: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(colour)
            TextField(prompt, text: $search.text)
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
        .padding(.horizontal, 12)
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
