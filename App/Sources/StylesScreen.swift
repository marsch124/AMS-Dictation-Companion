import SwiftUI
import DictationCore

/// The five styles, and which style each app gets.
struct StylesScreen: View {
    @EnvironmentObject var store: Store

    private var colour: Color { Part.styles.colour }

    private struct AppRow: Identifiable { let id: String; let name: String }

    private var apps: [AppRow] {
        var byID: [String: String] = [
            "com.apple.mail": "Mail", "com.apple.MobileSMS": "Messages", "com.apple.Notes": "Notes",
        ]
        for seen in SeenApps.all { byID[seen.id] = seen.name }
        for own in store.library.liveAppStyles { byID[own.id] = own.appName }
        return byID.map { AppRow(id: $0.key, name: $0.value) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func chosen(_ id: String) -> AppStyle? {
        store.library.liveAppStyles.first { $0.id == id }
    }

    private func binding(_ app: AppRow) -> Binding<Style> {
        Binding(
            get: { Styles.style(forBundleID: app.id, chosen: store.library.appStyles) },
            set: { store.setStyle($0, bundleID: app.id, appName: app.name) }
        )
    }

    var body: some View {
        List {
            Section {
                ForEach(Style.allCases) { style in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: style.symbol).foregroundStyle(colour).frame(width: 22)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(style.name).font(.body.weight(.semibold))
                            Text(style.hint).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("The five styles").font(.subheadline.weight(.semibold)).foregroundStyle(colour)
            }
            Section {
                Text("On the Mac the style follows the app you dictate into. While you dictate, tap Shift to change it.")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(apps) { app in
                    HStack(spacing: 8) {
                        Text(app.name).font(.body)
                        Spacer(minLength: 4)
                        if chosen(app.id) != nil {
                            Button("Back to standard") { store.removeAppStyle(app.id) }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(colour)
                                .buttonStyle(.borderless)
                                .accessibilityIdentifier("backToStandard")
                        }
                        Picker("Style", selection: binding(app)) {
                            ForEach(Style.allCases) { Text($0.name).tag($0) }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .tint(colour)
                    }
                }
            } header: {
                Text("Style by app").font(.subheadline.weight(.semibold)).foregroundStyle(colour)
            }
        }
        .accessibilityIdentifier("stylesList")
        .navigationTitle(Part.styles.title)
    }
}
