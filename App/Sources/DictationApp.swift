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
        MenuBarExtra {
            MenuBarMenu()
                .environmentObject(model.dictation)
                .environmentObject(model.router)
        } label: {
            MenuBarMark(dictation: model.dictation)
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
            #if os(macOS)
            .environmentObject(model.mac)
            .environmentObject(model.whisper)
            #endif
            .preferredColorScheme(Launch.scheme)
            .task { await model.dictation.checkLanguages() }
    }
}

#if os(macOS)
/// The mark in the menu bar: a microphone, red while it listens.
struct MenuBarMark: View {
    @ObservedObject var dictation: Dictation
    var body: some View {
        if dictation.isListening {
            Image(systemName: "mic.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(.red)
                .accessibilityLabel("AMS Dictation Companion, listening")
        } else {
            Image(systemName: "mic")
                .accessibilityLabel("AMS Dictation Companion")
        }
    }
}

/// The menu under the mark. It ends with Settings… and Quit, like every AMS menu bar app.
struct MenuBarMenu: View {
    @EnvironmentObject private var dictation: Dictation
    @EnvironmentObject private var router: Router
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(dictation.isListening ? "Listening…" : "Ready — hold the key and speak")
        Divider()
        // 0.2: the four languages straight in the menu, one click each; the tick shows the one in use.
        Picker("Language", selection: $dictation.language) {
            ForEach(LanguageChoice.allCases) { Text($0.name).tag($0) }
        }
        .pickerStyle(.inline)
        Divider()
        Button("Open AMS Dictation Companion") { show(.dictate) }
        Button("Texts") { show(.texts) }
        Divider()
        Button("Settings…") { show(.settings) }
            .keyboardShortcut(",")
        Button("Quit AMS Dictation Companion") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func show(_ part: Part) {
        router.part = part
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
#endif
