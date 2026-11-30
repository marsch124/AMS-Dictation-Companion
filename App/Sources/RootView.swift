import SwiftUI
import DictationCore

/// The frame of the app: a side list on the Mac and the iPad, tabs on the iPhone.
struct RootView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: Store
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var width
    #endif

    /// Styles follow the app you dictate into, which only the Mac can know.
    private var parts: [Part] {
        #if os(macOS)
        return Part.allCases
        #else
        return Part.allCases.filter { $0 != .styles }
        #endif
    }

    var body: some View {
        Group {
            #if os(macOS)
            split
            #else
            if width == .regular { split } else { tabs }
            #endif
        }
        .tint(router.part.colour)
        .safeAreaInset(edge: .top, spacing: 0) { fileNotice }
    }

    private var split: some View {
        NavigationSplitView {
            List(parts, selection: Binding(get: { Optional(router.part) }, set: { if let part = $0 { router.part = part } })) { part in
                Label {
                    Text(part.title)
                } icon: {
                    Image(systemName: part.symbol).foregroundStyle(part.colour)
                }
                .tag(part)
                .accessibilityIdentifier("part." + part.rawValue)
            }
            .navigationTitle("AMS Dictation")
            #if os(macOS)
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 240)
            #endif
        } detail: {
            NavigationStack { screen(router.part) }
        }
    }

    #if os(iOS)
    private var tabs: some View {
        TabView(selection: $router.part) {
            ForEach(parts) { part in
                NavigationStack { screen(part) }
                    .tabItem { Label(part.title, systemImage: part.symbol) }
                    .tag(part)
            }
        }
    }
    #endif

    @ViewBuilder
    private func screen(_ part: Part) -> some View {
        switch part {
        case .dictate: DictateScreen()
        case .texts: TextsScreen()
        case .words: WordsScreen()
        case .phrases: PhrasesScreen()
        case .styles: StylesScreen()
        case .settings: SettingsScreen()
        }
    }

    /// One line at the top when the shared file is not in its normal state, with what to do.
    @ViewBuilder
    private var fileNotice: some View {
        switch store.fileState {
        case .ready:
            EmptyView()
        case .looking:
            notice("Looking for your words and texts in iCloud…", button: "Start without waiting") { store.startWithoutWaiting() }
        case .waiting:
            notice("iCloud has not handed over your file yet. Nothing is overwritten meanwhile.", button: "Try again") { store.syncNow() }
        case .damaged:
            notice("The file in iCloud cannot be read. It is kept as it is.", button: "Use this device's copy") { store.keepThisDevice() }
        }
    }

    private func notice(_ words: String, button: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.icloud").foregroundStyle(.orange)
            Text(words).font(.footnote)
            Spacer(minLength: 4)
            Button(button, action: action).font(.footnote.weight(.semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.orange.opacity(0.14))
        .accessibilityIdentifier("fileNotice")
    }
}
