#if os(macOS)
import SwiftUI
import AppKit
import AVFoundation
import ServiceManagement
import DictationCore

// Everything that only the Mac has: the hold key, the pill at the bottom of the screen,
// putting the text where the cursor is, and the three permissions that takes.

/// The key you hold to dictate.
enum HoldKey: String, CaseIterable, Identifiable {
    case globe, rightOption, rightCommand, rightControl
    var id: String { rawValue }
    var name: String {
        switch self {
        case .globe: return "Globe key (fn)"
        case .rightOption: return "Right Option ⌥"
        case .rightCommand: return "Right Command ⌘"
        case .rightControl: return "Right Control ⌃"
        }
    }
    /// Short, for the sentence on the Dictate page.
    var short: String {
        switch self {
        case .globe: return "the Globe key (fn)"
        case .rightOption: return "the right Option key ⌥"
        case .rightCommand: return "the right Command key ⌘"
        case .rightControl: return "the right Control key ⌃"
        }
    }
    var keyCode: Int64 {
        switch self { case .globe: return 63; case .rightOption: return 61; case .rightCommand: return 54; case .rightControl: return 62 }
    }
    /// Is this key down, going by the flags of a "modifier keys changed" event?
    func isDown(_ flags: CGEventFlags) -> Bool {
        switch self {
        case .globe: return flags.contains(.maskSecondaryFn)
        case .rightOption: return flags.rawValue & 0x40 != 0
        case .rightCommand: return flags.rawValue & 0x10 != 0
        case .rightControl: return flags.rawValue & 0x2000 != 0
        }
    }
}

/// The three things macOS must allow. Each is asked for once; the owner can change them in System Settings.
enum Permission: String, CaseIterable, Identifiable {
    case microphone, keys, insert
    var id: String { rawValue }
    var title: String {
        switch self {
        case .microphone: return "Microphone"
        case .keys: return "Input Monitoring"
        case .insert: return "Accessibility"
        }
    }
    var why: String {
        switch self {
        case .microphone: return "To hear you."
        case .keys: return "To notice the hold key in any app."
        case .insert: return "To put the text where your cursor is."
        }
    }
    var isGiven: Bool {
        switch self {
        case .microphone: return AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        case .keys: return CGPreflightListenEventAccess()
        case .insert: return CGPreflightPostEventAccess()
        }
    }
    /// Asks macOS (it shows its own question the first time), then opens the right page of System Settings.
    func ask() {
        switch self {
        case .microphone:
            if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
                AVCaptureDevice.requestAccess(for: .audio) { _ in }
                return
            }
        case .keys:
            if CGRequestListenEventAccess() { return }
        case .insert:
            if CGRequestPostEventAccess() { return }
        }
        let pane: String
        switch self {
        case .microphone: pane = "Privacy_Microphone"
        case .keys: pane = "Privacy_ListenEvent"
        case .insert: pane = "Privacy_Accessibility"
        }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane) {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Watches the keyboard without changing anything that is typed (listen only).
final class KeyTap {
    enum Event { case hold(Bool), shift, control, key(Int64) }

    var holdKey: HoldKey = .globe
    /// Called on the main thread.
    var onEvent: ((Event) -> Void)?
    private var port: CFMachPort?
    private var holdIsDown = false

    var isRunning: Bool { port != nil }

    func start() -> Bool {
        if port != nil { return true }
        guard CGPreflightListenEventAccess() else { return false }
        let mask = (1 << CGEventType.flagsChanged.rawValue) | (1 << CGEventType.keyDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, info in
            if let info {
                Unmanaged<KeyTap>.fromOpaque(info).takeUnretainedValue().handle(type: type, event: event)
            }
            return Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                                           eventsOfInterest: CGEventMask(mask), callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        self.port = port
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    private func handle(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return
        }
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        if type == .keyDown {
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 { onEvent?(.key(code)) }
            return
        }
        guard type == .flagsChanged else { return }
        let flags = event.flags
        if code == holdKey.keyCode {
            let down = holdKey.isDown(flags)
            if down != holdIsDown {
                holdIsDown = down
                onEvent?(.hold(down))
            }
        } else if code == 56 || code == 60 {
            if flags.contains(.maskShift) { onEvent?(.shift) }
        } else if code == 59 || code == 62 {
            if flags.contains(.maskControl) { onEvent?(.control) }
        }
    }
}

/// Puts the text where the cursor is: on the clipboard, then ⌘V, then the old clipboard comes back.
enum Inserter {
    /// 0.4.2: TYPES the text where the cursor is — the clipboard is never touched (before: clipboard + ⌘V, and
    /// only plain text was put back, so a copied picture or file was lost). True when typed; false when typing is
    /// not allowed (Accessibility) — then, and only then, the text goes on the clipboard so it is not lost.
    static func insert(_ text: String) -> Bool {
        guard CGPreflightPostEventAccess() else {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            return false
        }
        let source = CGEventSource(stateID: .combinedSessionState)
        for step in TypingPlan.steps(for: text) {
            switch step {
            case .text(let piece):
                let letters = Array(piece.utf16)
                for down in [true, false] {
                    let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)
                    event?.flags = []
                    event?.keyboardSetUnicodeString(stringLength: letters.count, unicodeString: letters)
                    event?.post(tap: .cgSessionEventTap)
                }
            case .newLine:
                for down in [true, false] {
                    let event = CGEvent(keyboardEventSource: source, virtualKey: 36, keyDown: down)
                    event?.flags = .maskShift
                    event?.post(tap: .cgSessionEventTap)
                }
            }
            usleep(2_000)   // a breath between pieces, so slow apps keep the order
        }
        return true
    }
}

/// What the pill shows.
enum PillState: Equatable {
    case listening, working
    /// A short word after the work: "Copied — press ⌘V", or what went wrong.
    case note(String)
    /// 0.3.2: the text is in ("Typed in" or "Copied — press ⌘V"), with a "Fix a word" button for a few seconds.
    case done(String)
    /// 0.3.2: macOS does not allow something yet; the button opens the right page of System Settings.
    case missing(Permission)

    /// Only a pill with a button takes clicks; otherwise clicks go through to the app below.
    var takesClicks: Bool {
        switch self { case .done, .missing: return true; default: return false }
    }
}

/// The small dark pill at the bottom of the screen.
struct PillView: View {
    var state: PillState
    var level: Float
    var locked: Bool
    var language: String
    var style: String
    var onFix: () -> Void = {}
    var onAllow: () -> Void = {}

    var body: some View {
        // 0.4.5, his asks: nothing bold, no padding to speak of, lighter coloured waves.
        HStack(spacing: 6) {
            switch state {
            case .listening:
                if locked {
                    Image(systemName: "lock").font(.caption).foregroundStyle(.white)
                        .accessibilityLabel("Locked on")
                }
                LevelBars(level: level)
                Text(language).font(.caption).foregroundStyle(.white.opacity(0.75))
                Text(style).font(.callout).foregroundStyle(.white)
                Text("⇧ style · ⌃ language").font(.caption).foregroundStyle(.white.opacity(0.6))
            case .working:
                ProgressView().controlSize(.small).colorScheme(.dark)
                Text("Writing…").font(.callout).foregroundStyle(.white)
            case .note(let words):
                Text(words).font(.callout).foregroundStyle(.white)
            case .done(let words):
                Image(systemName: "checkmark").font(.callout).foregroundStyle(.green)
                    .accessibilityHidden(true)
                Text(words).font(.callout).foregroundStyle(.white)
                Button(action: onFix) {
                    Label("Fix a word", systemImage: "character.cursor.ibeam")
                }
                .buttonStyle(PillButtonStyle())
                .accessibilityIdentifier("pill.fix")
            case .missing(let permission):
                Circle().fill(.orange).frame(width: 8, height: 8).accessibilityHidden(true)
                Text("\(permission.title) is not allowed").font(.callout).foregroundStyle(.white)
                Button(action: onAllow) {
                    Label("Allow", systemImage: "gearshape")
                }
                .buttonStyle(PillButtonStyle())
                .accessibilityIdentifier("pill.allow")
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(Color(white: 0.11), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pill")
    }
}

/// The one button a pill can have: light on the dark pill.
struct PillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout)
            .foregroundStyle(.black)
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(.white.opacity(configuration.isPressed ? 0.7 : 0.92), in: Capsule())
            .contentShape(Capsule())
    }
}

/// Five bars that move with the voice — 0.4.5: thin, each its own colour (his ask: coloured, much lighter).
struct LevelBars: View {
    var level: Float
    private let shape: [CGFloat] = [0.45, 0.8, 1.0, 0.7, 0.4]
    private let colours: [Color] = [.blue, .purple, .pink, .orange, .yellow]
    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(0..<5, id: \.self) { i in
                Capsule().fill(colours[i].opacity(0.9))
                    .frame(width: 1.5, height: max(3, 16 * CGFloat(level) * shape[i]))
            }
        }
        .frame(height: 16)
        .animation(.easeOut(duration: 0.12), value: level)
        .accessibilityHidden(true)
    }
}

/// 0.4.5: how see-through the pill is, chosen in Settings (0 % = solid … 70 %).
enum PillLook {
    static let key = "pillSeeThrough"
    static let standard = 0.15
    static var seeThrough: Double { UserDefaults.standard.object(forKey: key) as? Double ?? standard }
    static var solidity: CGFloat { CGFloat(1 - min(max(seeThrough, 0), 0.7)) }
}

/// The pill's own little window: floats over everything, never takes the keyboard, lets clicks through.
@MainActor
final class PillWindow {
    private var panel: NSPanel?

    func show<Content: View>(_ content: Content, takesClicks: Bool = false) {
        let size = NSSize(width: 460, height: 60)
        let panel = self.panel ?? {
            let p = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.level = .statusBar
            p.ignoresMouseEvents = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            p.hidesOnDeactivate = false
            self.panel = p
            return p
        }()
        panel.ignoresMouseEvents = !takesClicks
        panel.contentView = NSHostingView(rootView: content.frame(width: size.width, height: size.height, alignment: .bottom))
        // 0.4.5 put it bottom LEFT (it sat in the middle, over text fields); 0.4.6, his "move it back half ways":
        // its middle now sits a quarter of the screen in from the left.
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        if let area = screen?.visibleFrame {
            panel.setFrame(NSRect(x: area.minX + area.width / 4 - size.width / 2, y: area.minY + 14, width: size.width, height: size.height), display: true)   // 0.4.7: 10 pt higher (his ask)
        }
        // How solid the pill is (Settings › Pill: see-through); 1 = solid.
        panel.alphaValue = PillLook.solidity
        panel.orderFrontRegardless()
    }

    func hide() { panel?.orderOut(nil) }
}

/// Joins the hold key, the pill, the dictation and the inserting.
@MainActor
final class MacController: ObservableObject {
    @Published var holdKey: HoldKey {
        didSet { UserDefaults.standard.set(holdKey.rawValue, forKey: "holdKey"); tap.holdKey = holdKey }
    }
    /// Is the keyboard being watched (Input Monitoring given and the watch running)?
    @Published private(set) var watching = false
    /// Changes whenever the permissions are looked at again, so the screens redraw.
    @Published private(set) var permissionsChecked = Date()
    @Published var startsAtLogin: Bool = SMAppService.mainApp.status == .enabled

    private let dictation: Dictation
    private let store: Store
    private let tap = KeyTap()
    private let pill = PillWindow()
    private let panels = SmallPanels()
    private var pillTimer: DispatchWorkItem?
    private var gesture = KeyGesture()
    private var pendingStart: DispatchWorkItem?
    private var pillState: PillState?
    private var watchers: [Any] = []
    private var timer: Timer?

    init(dictation: Dictation, store: Store) {
        self.dictation = dictation
        self.store = store
        holdKey = UserDefaults.standard.string(forKey: "holdKey").flatMap(HoldKey.init(rawValue:)) ?? .globe
        tap.holdKey = holdKey
    }

    func start() {
        guard !Launch.sample else { return }
        tap.onEvent = { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }
        watching = tap.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.sayMissingPermission() }
        // Permissions can be given at any time in System Settings: look again every few seconds.
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if !self.watching { self.watching = self.tap.start() }
                self.permissionsChecked = Date()
            }
        }
        // The pill follows the dictation.
        watchers.append(dictation.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async { self?.redrawPill() }
        })
    }

    func setStartsAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {}
        startsAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: Keys

    private func handle(_ event: KeyTap.Event) {
        let now = ProcessInfo.processInfo.systemUptime
        switch event {
        case .hold(let down):
            perform(gesture.handle(down ? .down : .up, at: now))
        case .key(let code):
            guard gesture.isListening else { return }
            perform(gesture.handle(code == 53 ? .escape : .otherKey, at: now))
        case .shift:
            if dictation.isListening { dictation.style = dictation.style.next }
        case .control:
            // The right Control key cannot change the language while it is the hold key itself.
            if dictation.isListening, holdKey != .rightControl { dictation.language = dictation.language.next }
        }
    }

    private func perform(_ actions: [KeyGesture.Action]) {
        for action in actions {
            switch action {
            case .start:
                // Wait a moment before the microphone goes on, so a quick tap of the key
                // (or the key used in a shortcut) never switches it on at all.
                let locking = actions.contains(.lock)
                pendingStart?.cancel()
                let work = DispatchWorkItem { [weak self] in self?.beginListening() }
                pendingStart = work
                DispatchQueue.main.asyncAfter(deadline: .now() + (locking ? 0 : 0.18), execute: work)
            case .lock:
                dictation.locked = true
            case .cancel:
                pendingStart?.cancel()
                pendingStart = nil
                dictation.cancel()
                dictation.locked = false
                setPill(nil)
            case .deliver:
                pendingStart?.cancel()
                pendingStart = nil
                deliver()
            }
        }
    }

    private func beginListening() {
        pendingStart = nil
        let front = NSWorkspace.shared.frontmostApplication
        let own = front?.bundleIdentifier == Bundle.main.bundleIdentifier
        let bundleID = own ? nil : front?.bundleIdentifier
        let name = own ? "" : (front?.localizedName ?? "")
        if let bundleID, !name.isEmpty { SeenApps.note(bundleID: bundleID, name: name) }
        let style = Styles.style(forBundleID: bundleID, chosen: store.library.appStyles)
        let wantsLock = gesture.isLocked
        Task {
            let started = await dictation.start(style: style, app: name)
            if started {
                dictation.locked = wantsLock && gesture.isLocked
                if !gesture.isListening {
                    // The key was let go while macOS was still asking for the microphone.
                    dictation.cancel()
                    setPill(nil)
                } else {
                    setPill(.listening)
                }
            } else if case .failed(let why) = dictation.phase {
                note(why)
                dictation.clearFailure()
            }
        }
    }

    private func deliver() {
        guard dictation.isListening else { setPill(nil); return }
        setPill(.working)
        Task {
            let entry = await dictation.finish()
            if let entry {
                // 0.3.2: the pill stays a few seconds with "Fix a word", so a wrong word is taught right away.
                showFor(5, .done(Inserter.insert(entry.text) ? "Typed in" : "Copied — press ⌘V"))
            } else if case .failed(let why) = dictation.phase {
                note(why)
                dictation.clearFailure()
            } else {
                note("Nothing heard")
            }
        }
    }

    // MARK: Pill

    // MARK: Small windows (0.3.2: AppKit panels, so the pill can open them too)

    func showFix() {
        setPill(nil)
        panels.showFix(store: store)
    }

    func showAddWord() {
        panels.showAddWord(store: store)
    }

    /// The pill in a state for some seconds, then gone (unless something newer is showing by then).
    private func showFor(_ seconds: Double, _ state: PillState) {
        setPill(state)
        pillTimer?.cancel()
        let work = DispatchWorkItem { [weak self] in
            if self?.pillState == state { self?.setPill(nil) }
        }
        pillTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// 0.3.2: a missing permission is said by the pill at start (the big window no longer opens by itself).
    private func sayMissingPermission() {
        guard let missing = Permission.allCases.first(where: { !$0.isGiven }) else { return }
        showFor(12, .missing(missing))
    }

    private func note(_ words: String) {
        setPill(.note(words))
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            if self?.pillState == .note(words) { self?.setPill(nil) }
        }
    }

    private func setPill(_ state: PillState?) {
        pillState = state
        redrawPill()
    }

    private func redrawPill() {
        guard let pillState else { pill.hide(); return }
        pill.show(PillView(state: pillState, level: dictation.level, locked: dictation.locked,
                           language: dictation.language.short, style: dictation.style.name,
                           onFix: { [weak self] in self?.showFix() },
                           onAllow: { [weak self] in
                               if case .missing(let permission) = self?.pillState { permission.ask() }
                               self?.setPill(nil)
                           }),
                  takesClicks: pillState.takesClicks)
    }
}

/// Keeps the app running in the menu bar when its window is closed.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    /// 0.3: no Dock icon; the app lives in the menu bar.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
    }
    /// 0.3.1: opening the app again (Alfred, Finder, Spotlight) opens its window. Before, nothing happened, and with
    /// the menu-bar microphone hidden (behind the notch, or in a menu-bar tidying app) there was no way in.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        NotificationCenter.default.post(name: .openMainWindow, object: nil)
        return false
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        Task { @MainActor in
            AppModel.shared.mac.start()
            AppModel.shared.whisper.start()   // loads Whisper when it is switched on (0.2)
            // Pictures and screen tests: `-open:fixLast|addWord` opens that small window at start.
            switch Launch.value("open") {
            case "fixLast": AppModel.shared.mac.showFix()
            case "addWord": AppModel.shared.mac.showAddWord()
            default: break
            }
        }
    }
}
#endif
