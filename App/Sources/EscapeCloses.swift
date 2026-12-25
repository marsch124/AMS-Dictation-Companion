#if os(macOS)
import AppKit
import DictationCore

/// 0.24, his ask: Escape closes the big window. With text in a page's search field the first press
/// empties the field and the next one closes. Small windows and pop-up forms keep their own Cancel.
/// The rule itself is `EscapeKey.action` (Core, tested); this only reads the window and does what it says.
@MainActor
enum EscapeCloses {
    private static var monitor: Any?

    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { handle(event) } ? nil : event
        }
        selfCheck()
    }

    /// The app's one big window (scene id "main"): not a small panel, not the pill, not a pop-up form.
    static func isBigWindow(_ window: NSWindow?) -> Bool {
        guard let window, !(window is NSPanel), !window.isSheet else { return false }
        return window.identifier?.rawValue.hasPrefix("main") == true
    }

    /// True when the key was ours and must go no further.
    private static func handle(_ event: NSEvent) -> Bool {
        guard event.keyCode == 53,
              event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty else { return false }
        let window = event.window
        let model = AppModel.shared
        let action = EscapeKey.action(
            bigWindow: isBigWindow(window),
            formOpen: window?.attachedSheet != nil,
            composing: (window?.firstResponder as? NSTextView)?.hasMarkedText() ?? false,
            // Also "just stopped by this very press": the key watcher can run before this one and end the dictation first.
            dictating: model.dictation.phase == .listening || model.dictation.phase == .working
                || ProcessInfo.processInfo.systemUptime - model.mac.escapeStoppedAt < 0.5,
            searching: [.words, .texts, .phrases].contains(model.router.part) && !model.search.text.isEmpty)
        // A held key repeats: it must not empty the search and close the window in one go.
        if event.isARepeat { return action != .pass }
        switch action {
        case .pass:
            return false
        case .clearSearch:
            model.search.text = ""
            return true
        case .closeWindow:
            window?.performClose(nil)
            // Back to the app you were in, as after a small window — unless a small window of ours is still open,
            // or the pill is on screen (hiding the app would take its Undo and Fix buttons away with it).
            let another = NSApplication.shared.windows.contains {
                $0 !== window && $0.isVisible && ($0 is NSPanel || $0.styleMask.contains(.titled))
            }
            if window?.isVisible == false && !another { NSApplication.shared.hide(nil) }
            return true
        }
    }

    /// Checks only: `-pressEscape:2` sends the key to the big window that many times, 1.5 s apart, and writes what
    /// it found before and after each press (run with `open --stderr <file>`). Never runs without the launch word.
    private static func selfCheck() {
        guard let times = Launch.value("pressEscape").flatMap(Int.init), times > 0 else { return }
        func state(_ label: String) {
            let big = NSApplication.shared.windows.first { isBigWindow($0) }
            let line = "escape-check \(label): window=\(big?.identifier?.rawValue ?? "none") visible=\(big?.isVisible ?? false) "
                + "search=\"\(AppModel.shared.search.text)\" hidden=\(NSApplication.shared.isHidden)\n"
            FileHandle.standardError.write(Data(line.utf8))
        }
        for press in 0..<times {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3 + Double(press) * 1.5) {
                state("before \(press + 1)")
                guard let big = NSApplication.shared.windows.first(where: { isBigWindow($0) && $0.isVisible }),
                      let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                                 timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: big.windowNumber,
                                                 context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}",
                                                 isARepeat: false, keyCode: 53) else { return }
                NSApplication.shared.postEvent(key, atStart: false)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { state("after \(press + 1)") }
            }
        }
    }
}
#endif
