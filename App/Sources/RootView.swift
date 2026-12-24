import SwiftUI
import DictationCore

/// The frame of the app: a side list on the Mac and the iPad, tabs on the iPhone.
struct RootView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var search: WordSearchBox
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
        // 0.24: leaving My words, or closing the window, empties its search — coming back always shows every word.
        // Here and not in the page's own onDisappear: on the Mac that one also runs once while the window is built.
        .onChange(of: router.part) { _, part in if part != .words { search.text = "" } }
        .onDisappear { search.text = "" }
        #if os(iOS)
        // 0.4: the keyboard opens the app with amsdictation://keyboard?style=… → listen at once on a full page.
        .onOpenURL { url in
            if let style = KeyboardHandoff.request(from: url) { router.keyboardStyle = style }
        }
        .fullScreenCover(item: Binding(get: { router.keyboardStyle.map(KeyboardAsk.init) },
                                       set: { router.keyboardStyle = $0?.style })) { ask in
            KeyboardSessionView(style: ask.style) { router.keyboardStyle = nil }
        }
        .overlay(alignment: .bottom) {
            // Pictures only: the keyboard as it looks under another app's text.
            if let demo = Launch.value("keyboardDemo") {
                let state = { () -> KeyboardState in
                    let s = KeyboardState(); s.style = .polite; s.fullAccess = demo != "noaccess"; return s
                }()
                KeyboardView(state: state) {
                    AnyView(Image(systemName: "globe").font(.title3).frame(width: 48, height: 42)
                        .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 8)))
                }
                .frame(height: 250)
                .background(Color(uiColor: .systemGray5))
            }
        }
        #endif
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
            NavigationStack { page(router.part) }
        }
    }

    #if os(iOS)
    private var tabs: some View {
        TabView(selection: $router.part) {
            ForEach(parts) { part in
                NavigationStack { page(part) }
                    .tabItem { Label(part.title, systemImage: part.symbol) }
                    .tag(part)
            }
        }
    }
    #endif

    /// A part's screen with the iCloud notice above it. The notice belongs to the page, under its title:
    /// laid over the whole window it covered the side list and the window's top bar (0.1).
    private func page(_ part: Part) -> some View {
        screen(part).safeAreaInset(edge: .top, spacing: 0) { fileNotice }
    }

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
        switch Launch.notice ?? store.fileState {
        case .ready:
            EmptyView()
        case .looking:
            notice("Looking for your words and texts in iCloud… First device with this app? Then there is nothing to wait for.",
                   button: "Start without waiting") { store.startWithoutWaiting() }
        case .waiting:
            notice("iCloud has not handed over your file yet. Nothing is overwritten meanwhile.", button: "Try again") { store.syncNow() }
        case .damaged:
            notice("The file in iCloud cannot be read. It is kept as it is.", button: "Use this device's copy") { store.keepThisDevice() }
        }
    }

    private func notice(_ words: String, button: String, action: @escaping () -> Void) -> some View {
        // On the iPhone the button goes under the words: side by side it took half the width and cut the sentence.
        #if os(iOS)
        let stacked = width == .compact
        #else
        let stacked = false
        #endif
        let words = HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.icloud").foregroundStyle(.orange)
            // No fixedSize here: at its narrowest a long sentence becomes one letter per line, and that
            // made the window's smallest height taller than the screen (the top of the window was cut off).
            Text(words).font(.footnote).lineLimit(4)
        }
        let press = Button(button, action: action)
            .buttonStyle(SideButtonStyle(colour: .orange))
            .accessibilityIdentifier("fileNotice.button")
        return Group {
            if stacked {
                VStack(alignment: .leading, spacing: 6) { words; press }
            } else {
                HStack(alignment: .center, spacing: 8) { words; Spacer(minLength: 4); press.fixedSize() }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Only behind the line itself: without this the tint also runs up into the window's top bar.
        .background(.orange.opacity(0.14), ignoresSafeAreaEdges: [])
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("fileNotice")
    }
}
