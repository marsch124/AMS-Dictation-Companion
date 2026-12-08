import SwiftUI
import DictationCore
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

private func imageExists(_ name: String) -> Bool {
    #if canImport(UIKit)
    return UIImage(named: name) != nil
    #elseif canImport(AppKit)
    return NSImage(named: name) != nil
    #else
    return false
    #endif
}

/// "How it works": each part is one picture and a few one-sentence lines, then "Signs in this app".
struct HowItWorksView: View {
    @Environment(\.colorScheme) private var scheme
    @State private var bigPicture: String?

    private func pictureName(_ base: String) -> String? {
        let named = base + (scheme == .dark ? "-dark" : "-light")
        if imageExists(named) { return named }
        return imageExists(base) ? base : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Link("Course: learn it with a practice screen", destination: URL(string: "https://claude.ai/artifact/KULR5iqrVBfvJPSjp8M489")!)
                    .font(.headline)
                    .foregroundStyle(.blue)
                    .accessibilityIdentifier("guide-course")
                ForEach(Guide.parts) { part in
                    VStack(alignment: .leading, spacing: 5) {
                        PartHeading(text: part.title, colour: .blue)
                        if let base = part.picture, let name = pictureName(base) {
                            Button { bigPicture = name } label: {
                                Image(name).resizable().scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .frame(maxHeight: 260)
                        }
                        ForEach(Array(part.lines.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 5) {
                    PartHeading(text: "Signs in this app", colour: .blue)
                    ForEach(Array(Guide.signs.enumerated()), id: \.offset) { _, sign in
                        (Text(sign.mark).font(.subheadline.weight(.semibold)) + Text(" — " + sign.meaning).font(.subheadline))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(14)
        }
        .accessibilityIdentifier("howItWorks")
        .navigationTitle("How it works")
        .sheet(item: Binding(get: { bigPicture.map(BigPicture.init) }, set: { bigPicture = $0?.name })) { picture in
            VStack(spacing: 8) {
                ScrollView { Image(picture.name).resizable().scaledToFit() }
                Button { bigPicture = nil } label: { Text("Done").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle(colour: .blue))
                    .keyboardShortcut(.defaultAction)
            }
            .padding(14)
            .macSheetSize(width: 560, height: 560)
        }
    }

    private struct BigPicture: Identifiable { let name: String; var id: String { name } }
}

/// "What's new": every version, newest first.
struct WhatsNewView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Guide.news) { release in
                    VStack(alignment: .leading, spacing: 4) {
                        PartHeading(text: "Version \(release.version) — \(release.date)", colour: .blue)
                        ForEach(Array(release.items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("•").font(.subheadline).foregroundStyle(.secondary)
                                Text(item).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
        .accessibilityIdentifier("whatsNew")
        .navigationTitle("What's new")
    }
}
