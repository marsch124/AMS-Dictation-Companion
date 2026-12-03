#if os(macOS)
import SwiftUI

/// 0.13: Settings › Pill shortcuts — three switches, each with a small picture of the pill as it looks.
struct PillShortcutsSection: View {
    @AppStorage(PillOptions.numberKey) private var numberKeys = true
    @AppStorage(PillOptions.redoKey_) private var redoKey = true
    @AppStorage(PillOptions.slimKey) private var slim = true
    private let colour = Part.settings.colour

    var body: some View {
        Section("Pill shortcuts") {
            row("Number keys fix a word", "After a dictation each word in the pill gets a number. Press ⌃⌥ and the number to fix that word.",
                $numberKeys, "settings.pill.numbers") {
                MiniPill {
                    HStack(spacing: 5) {
                        ForEach(Array(["Okay,", "I", "would", "like"].enumerated()), id: \.offset) { i, w in
                            Text(w).font(.caption).foregroundStyle(.white)
                                .overlay(alignment: .topLeading) {
                                    if numberKeys {
                                        Text("\(i + 1)").font(.system(size: 8)).foregroundStyle(.white)
                                            .frame(width: 11, height: 11).background(Color.blue, in: Circle()).offset(x: -4, y: -9)
                                    }
                                }
                        }
                    }.padding(.top, numberKeys ? 8 : 0)
                }
            }
            row("One key to redo", "⌃⌥ Space removes the text just typed and listens again, locked on. Tap the hold key once to finish.",
                $redoKey, "settings.pill.redo") {
                MiniPill {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark").font(.caption).foregroundStyle(.green)
                        Text("Typed in").font(.caption).foregroundStyle(.white)
                        Image(systemName: "arrow.right").font(.caption2).foregroundStyle(.white.opacity(0.6))
                        Circle().fill(.red).frame(width: 6, height: 6)
                        Text("Listening…").font(.caption).foregroundStyle(.white)
                    }
                }
            }
            row("Slim pill while you hold the key", "The style and language chips show only when dictation is locked on. Holding shows just the words and the level.",
                $slim, "settings.pill.slim") {
                MiniPill {
                    HStack(spacing: 6) {
                        Text("to see a").font(.caption).foregroundStyle(.white)
                        if !slim {
                            VStack(spacing: 1) {
                                Text("Polite").font(.system(size: 9)).foregroundStyle(.cyan)
                                    .frame(width: 34).background(Color.blue.opacity(0.25), in: RoundedRectangle(cornerRadius: 4))
                                Text("EN").font(.system(size: 9)).foregroundStyle(.purple)
                                    .frame(width: 34).background(Color.purple.opacity(0.25), in: RoundedRectangle(cornerRadius: 4))
                            }
                        }
                    }
                }
            }
        }
    }

    private func row<P: View>(_ title: String, _ note: String, _ on: Binding<Bool>, _ id: String,
                              @ViewBuilder picture: () -> P) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(title, isOn: on).accessibilityIdentifier(id)
            picture()
            Text(note).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// A tiny dark pill for the pictures.
private struct MiniPill<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.18), lineWidth: 1))
            .accessibilityHidden(true)
    }
}
#endif
