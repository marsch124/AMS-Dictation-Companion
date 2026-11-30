import SwiftUI
import DictationCore
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Everything dictated in the last 30 days, newest first, grouped by day.
struct TextsScreen: View {
    @EnvironmentObject var store: Store
    @State private var copiedID: UUID?
    @State private var confirmRemoveAll = false

    private var colour: Color { Part.texts.colour }

    private var days: [(day: Date, entries: [TextEntry])] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: store.library.liveTexts) { cal.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { (day: $0, entries: grouped[$0] ?? []) }
    }

    private func dayTitle(_ day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return "Today" }
        if cal.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(date: .long, time: .omitted)
    }

    private func copy(_ entry: TextEntry) {
        #if canImport(UIKit)
        UIPasteboard.general.string = entry.text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(entry.text, forType: .string)
        #endif
        copiedID = entry.id
        let id = entry.id
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if copiedID == id { copiedID = nil }
        }
    }

    var body: some View {
        List {
            ForEach(days, id: \.day) { group in
                Section {
                    ForEach(group.entries) { entry in
                        row(entry)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) { store.remove(entry) } label: { Text("Remove") }
                            }
                            .contextMenu {
                                Button { copy(entry) } label: { Label("Copy", systemImage: "doc.on.doc") }
                                Button(role: .destructive) { store.remove(entry) } label: { Text("Remove") }
                            }
                    }
                } header: {
                    Text(dayTitle(group.day)).font(.subheadline.weight(.semibold)).foregroundStyle(colour)
                }
            }
            if !days.isEmpty {
                Text("Texts are kept for 30 days on all your devices. Your voice is never kept.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("textsList")
        .overlay {
            if days.isEmpty {
                Text("Nothing dictated yet.").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(Part.texts.title)
        .toolbar {
            ToolbarItem {
                Button("Remove all") { confirmRemoveAll = true }
                    .foregroundStyle(colour)
                    .disabled(days.isEmpty)
                    .accessibilityIdentifier("removeAllTexts")
            }
        }
        .confirmationDialog("Remove all texts?", isPresented: $confirmRemoveAll, titleVisibility: .visible) {
            Button("Remove all", role: .destructive) { store.removeAllTexts() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func row(_ entry: TextEntry) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(entry.text).font(.body).lineLimit(3)
            HStack(spacing: 6) {
                LanguageTag(text: entry.language.short, colour: colour)
                Text(meta(entry)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 4)
                Button { copy(entry) } label: {
                    if copiedID == entry.id {
                        Label("Copied", systemImage: "checkmark")
                    } else {
                        Label("Copy", systemImage: "doc.on.doc")
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(colour)
                .buttonStyle(.borderless)
                .accessibilityIdentifier("copyText")
            }
        }
        .padding(.vertical, 1)
    }

    private func meta(_ entry: TextEntry) -> String {
        var parts = [entry.style.name]
        if !entry.app.isEmpty { parts.append(entry.app) }
        parts.append(entry.device)
        parts.append(entry.date.formatted(date: .omitted, time: .shortened))
        return parts.joined(separator: " · ")
    }
}
