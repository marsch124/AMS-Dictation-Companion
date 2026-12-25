import SwiftUI
import Combine
import DictationCore

/// The one set of objects the whole app shares.
@MainActor
final class AppModel {
    static let shared = AppModel()
    let store: Store
    let dictation: Dictation
    let router = Router()
    let search = SearchBox()
    #if os(macOS)
    let mac: MacController
    let whisper = Whisper()
    #endif

    private init() {
        store = Store(sample: Launch.sample)
        #if os(macOS)
        dictation = Dictation(store: store, whisper: whisper)
        mac = MacController(dictation: dictation, store: store)
        #else
        dictation = Dictation(store: store)
        #endif
    }
}

/// 0.24: what is typed in the search field (My words; 0.25 also Texts and Short phrases). One for all pages, emptied
/// when the page changes. Its own object: the Escape key (Mac) must be able to
/// empty it, and typing must not redraw the menu-bar menu, which watches the Router.
@MainActor
final class SearchBox: ObservableObject {
    /// `-search:bri` fills the field at start (pictures and the Escape check).
    @Published var text = Launch.value("search") ?? ""
}

/// Which part is on screen.
@MainActor
final class Router: ObservableObject {
    @Published var part: Part = {
        #if os(iOS)
        // The Styles page is on the Mac only.
        if Launch.part == .styles { return .dictate }
        #endif
        return Launch.part ?? .dictate
    }()
    /// 0.4: set when the keyboard opened the app; shows the listening page in that style.
    @Published var keyboardStyle: Style? = Launch.value("keyboard").flatMap(Style.init(rawValue:))
}

@main
struct DictationApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    #endif
    private let model = AppModel.shared

    var body: some Scene {
        #if os(macOS)
        Window("AMS Dictation Companion", id: "main") {
            content
                .frame(minWidth: 720, minHeight: 480)
        }
        .defaultSize(width: 860, height: 600)
        // The app lives in the menu bar; the window opens from its menu or when the app is opened again (0.3.2: never by itself).
        .defaultLaunchBehavior(MacLaunch.mainWindow)
        // 0.4: macOS reopened the window at start when it was open at the last quit ("Restoring windows" in his log,
        // 1 Dec 15:30) — that overrode the suppressed launch behaviour.
        .restorationBehavior(.disabled)
        MenuBarExtra {
            MenuBarMenu()
                .environmentObject(model.dictation)
                .environmentObject(model.router)
                .environmentObject(model.store)
                .environmentObject(model.mac)
        } label: {
            MenuBarMark(dictation: model.dictation, mac: model.mac)
        }
        #else
        WindowGroup {
            content
        }
        #endif
    }

    private var content: some View {
        RootView()
            .environmentObject(model.store)
            .environmentObject(model.dictation)
            .environmentObject(model.router)
            .environmentObject(model.search)
            #if os(macOS)
            .environmentObject(model.mac)
            .environmentObject(model.whisper)
            #endif
            .preferredColorScheme(Launch.scheme)
            .task { await model.dictation.checkLanguages() }
    }
}

#if os(iOS)
/// The keyboard's request, as an item for the full-screen page.
struct KeyboardAsk: Identifiable { let style: Style; var id: String { style.rawValue } }
#endif

#if os(macOS)
extension Notification.Name {
    /// Asks for the big window (the app was opened again while running, 0.3.1).
    static let openMainWindow = Notification.Name("AMSDictationOpenMainWindow")
}

/// The mark in the menu bar: a microphone, red while it listens.
/// It is the one view that is always alive, so it also opens the big window when the app is opened again.
struct MenuBarMark: View {
    @ObservedObject var dictation: Dictation
    /// 0.20: the start-up check — an orange dot on the mark when something is missing. Not observed as a whole:
    /// the controller changes every 3 seconds, and the mark must redraw only when the dot comes or goes (0.16.2 rule).
    let mac: MacController
    @State private var dot = false
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        mark
            .onReceive(mac.$needsALook.map { !$0.isEmpty }.removeDuplicates()) { dot = $0 }
            .onReceive(NotificationCenter.default.publisher(for: .openMainWindow)) { _ in
                openWindow(id: "main")
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
    }

    private var mark: some View {
        Image(nsImage: MenuBarIcon.image(listening: dictation.isListening, needsALook: dot))
            .accessibilityLabel(dictation.isListening ? "AMS Dictation Companion, listening"
                                : dot ? "AMS Dictation Companion, needs a look" : "AMS Dictation Companion")
    }
}

/// 0.4.1, his pick 6: a microphone with a small D at its foot (0.4.4: thin D, one point further right) — as small as the other menu-bar icons.
/// Drawn into one picture because a menu-bar label shows only a single image. Black-and-white (follows day and night),
/// red while it listens.
enum MenuBarIcon {
    /// 0.16.2: drawn once and kept — a new picture on every redraw made macOS replace the menu-bar icon each time.
    private static let idle = draw(listening: false)
    private static let busy = draw(listening: true)
    private static let attention = draw(listening: false, dot: true)
    static func image(listening: Bool, needsALook: Bool = false) -> NSImage {
        listening ? busy : needsALook ? attention : idle
    }

    /// 0.20: `dot` = a small orange dot at the top right (the start-up check found something missing). That picture
    /// cannot be a template (a template is one colour), so the mic and D are drawn in the menu bar's own text colour.
    private static func draw(listening: Bool, dot: Bool = false) -> NSImage {
        let size = NSSize(width: 18, height: 16)
        let image = NSImage(size: size, flipped: false) { _ in
            let colour: NSColor = listening ? .systemRed : dot ? .labelColor : .black
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
                .applying(.init(paletteColors: [colour]))
            if let mic = NSImage(systemSymbolName: listening ? "mic.fill" : "mic", accessibilityDescription: nil)?
                .withSymbolConfiguration(config) {
                let micSize = mic.size
                mic.draw(in: NSRect(x: 0, y: (size.height - micSize.height) / 2, width: micSize.width, height: micSize.height))
            }
            let letter = NSAttributedString(string: "D", attributes: [
                .font: NSFont.systemFont(ofSize: 8.5, weight: .regular),   // 0.4.4: not bold (his ask)
                .foregroundColor: colour,
            ])
            letter.draw(at: NSPoint(x: size.width - letter.size().width, y: -1))
            if dot {
                NSColor.systemOrange.setFill()
                NSBezierPath(ovalIn: NSRect(x: size.width - 6, y: size.height - 6, width: 6, height: 6)).fill()
            }
            return true
        }
        image.isTemplate = !listening && !dot
        return image
    }
}

/// Whether the big window opens when the app starts. 0.3.2: never by itself — a missing permission is said by the
/// pill instead (0.3 opened the window, which the owner did not want). Only pictures and screen tests open it.
enum MacLaunch {
    static var mainWindow: SceneLaunchBehavior {
        if Launch.value("open") != nil { return .suppressed }
        if Launch.sample || Launch.part != nil || Launch.show != nil { return .presented }
        return .suppressed
    }
}

/// The menu under the mark. It ends with Settings… and Quit, like every AMS menu bar app.
struct MenuBarMenu: View {
    @EnvironmentObject private var dictation: Dictation
    @EnvironmentObject private var mac: MacController
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: Store
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        // 0.20: what the start-up check found missing, first, in orange; a click opens Settings.
        if !mac.needsALook.isEmpty {
            ForEach(mac.needsALook, id: \.self) { line in
                Button { show(.settings) } label: {
                    Label("Needs a look: \(line)", systemImage: "exclamationmark.circle.fill")
                }
                .foregroundStyle(.orange)
            }
            Divider()
        }
        Text(dictation.isListening ? "Listening…" : "Ready — hold the key and speak")
        Divider()
        // 0.2: the four languages straight in the menu, one click each; the tick shows the one in use.
        Picker("Language", selection: $dictation.language) {
            ForEach(LanguageChoice.allCases) { Text($0.name).tag($0) }
        }
        .pickerStyle(.inline)
        Divider()
        // 0.4.3, his ask: the last texts straight from the menu (left or right click); a click types it in again.
        Menu("History") {
            let recent = Array(store.library.liveTexts.prefix(HistoryLine.count))
            if recent.isEmpty {
                Text("Nothing dictated yet")
            } else {
                Text("Click a text to type it in again")
                ForEach(recent) { entry in
                    Button(HistoryLine.line(for: entry)) { typeAgain(entry.text) }
                }
            }
            Divider()
            Button("All texts…") { show(.texts) }
        }
        Divider()
        // 0.3: teach it a word without opening the big window.
        Button("Add word…") { AppModel.shared.mac.showAddWord() }
        Button("Fix last dictation…") { AppModel.shared.mac.showFix() }
            .disabled(store.library.liveTexts.isEmpty)
        Divider()
        Button("Open AMS Dictation Companion") { show(.dictate) }
        Button("Texts") { show(.texts) }
        Divider()
        Button("Settings…") { show(.settings) }
            .keyboardShortcut(",")
        Button("Quit AMS Dictation Companion") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    /// The menu closes first and the keyboard goes back to the app below, then the text is typed (never pasted).
    private func typeAgain(_ text: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { _ = Inserter.insert(text) }
    }

    private func show(_ part: Part) {
        router.part = part
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
#endif
