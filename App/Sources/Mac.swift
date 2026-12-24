#if os(macOS)
import SwiftUI
import AppKit
import AVFoundation
import Speech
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
    enum Event { case hold(Bool), shift, control, key(Int64), combo(Int64) }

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
        if event.getIntegerValueField(.eventSourceUserData) == Inserter.marker { return }   // our own typing (0.5)
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        if type == .keyDown {
            // 0.8: ⌃⌥ + a letter — the pill's own shortcuts (Z = Undo; Ä = Fix a word since 0.16.3, was F). See PillKeys.
            let f = event.flags
            if f.contains(.maskControl), f.contains(.maskAlternate), !f.contains(.maskCommand), !f.contains(.maskShift) {
                onEvent?(.combo(code)); return
            }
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
        source?.userData = marker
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

    /// 0.5: every key this app presses carries this mark, so its own key watch does not take them for the owner's.
    static let marker: Int64 = 0x414D_5344

    /// 0.5 Undo: presses Delete once per letter that was typed.
    static func deleteBack(_ count: Int) {
        guard count > 0, CGPreflightPostEventAccess() else { return }
        let source = CGEventSource(stateID: .combinedSessionState)
        source?.userData = marker
        for _ in 0..<count {
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: 51, keyDown: down)
                event?.flags = []
                event?.post(tap: .cgSessionEventTap)
            }
            usleep(1_500)
        }
    }
}

/// 0.16.5: mends the dictated text where it really is. Reads the box you are writing in (Accessibility), finds the
/// last place the dictated text stands, selects exactly that, and types over it. Nothing is typed unless the
/// selection is confirmed, so it never writes into the wrong place.
enum TextMender {
    static func replace(_ old: String, with new: String) -> Bool {
        select(old) { $0 } && Inserter.insert(new)
    }

    static func append(_ extra: String, after old: String) -> Bool {
        select(old) { NSRange(location: $0.location + $0.length, length: 0) } && Inserter.insert(extra)
    }

    private static func select(_ old: String, _ pick: (NSRange) -> NSRange) -> Bool {
        let needle = old.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty, AXIsProcessTrusted(), let element = focusedElement() else { return false }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value) == .success,
              let text = value as? String else { return false }
        let found = (text as NSString).range(of: needle, options: .backwards)
        guard found.location != NSNotFound else { return false }
        let want = pick(found)
        var range = CFRange(location: want.location, length: want.length)
        guard let ax = AXValueCreate(.cfRange, &range),
              AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, ax) == .success else { return false }
        usleep(60_000)
        // Only type when the box confirms the selection.
        var now: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &now) == .success,
              let now, CFGetTypeID(now) == AXValueGetTypeID() else { return false }
        var got = CFRange()
        guard AXValueGetValue(now as! AXValue, .cfRange, &got) else { return false }
        return got.location == range.location && got.length == range.length
    }

    /// 0.21: the text right before the cursor in the box you are writing in (0.22: up to `max` letters, for the
    /// space and the capital); "" when the cursor is at the very start, nil when the box cannot be read.
    static func textBeforeCursor(max: Int = 40) -> String? {
        guard AXIsProcessTrusted(), let element = focusedElement() else { return nil }
        AXUIElementSetMessagingTimeout(element, 0.25)   // a hung app must not hold up the typing
        var selected: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &selected) == .success,
              let selected, CFGetTypeID(selected) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        guard AXValueGetValue(selected as! AXValue, .cfRange, &range), range.location >= 0 else { return nil }
        if range.location == 0 { return "" }
        // Ask the box for the letters before the cursor; fall back to its whole text.
        let count = min(max, range.location)
        var want = CFRange(location: range.location - count, length: count)
        if let ax = AXValueCreate(.cfRange, &want) {
            var piece: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString,
                                                          ax, &piece) == .success,
               let words = piece as? String, !words.isEmpty {
                return words
            }
        }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value) == .success,
              let text = value as? NSString, range.location <= text.length else { return nil }
        // Whole letters only (an emoji is two units): widen to full characters before cutting.
        let cut = text.rangeOfComposedCharacterSequences(for: NSRange(location: range.location - count, length: count))
        return text.substring(with: cut)
    }

    /// The text box that has the keyboard in the front app. Apps built on Chrome (Electron) show their boxes only
    /// after being asked once (`AXManualAccessibility`).
    private static func focusedElement() -> AXUIElement? {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) != .success {
            usleep(100_000)   // Chrome-based apps build their tree on the first ask
            guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success else { return nil }
        }
        guard let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        return (focused as! AXUIElement)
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
    /// 0.20.2: the sound check, run right in the pill (picked in the microphone pill's list).
    case check(CheckStep)

    enum CheckStep: Equatable { case recording, playing, verdict(MicPick.Verdict) }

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
    /// 0.5: the last words heard while you speak (a preview), and whether Undo is still safe.
    var heard: String = ""
    var canUndo: Bool = false
    var onFix: () -> Void = {}
    var onUndo: () -> Void = {}
    var onAllow: () -> Void = {}
    /// 0.11: tap a chip while the pill is locked on to change the style / language; tap a word after a dictation to fix it.
    var onStyle: () -> Void = {}
    var onPickLanguage: (LanguageChoice) -> Void = { _ in }
    var doneText: String = ""
    var onWord: (Int) -> Void = { _ in }

    /// Two-row pills (listening; done with the typed words on top) have the larger corners.
    private var tall: Bool {
        if state == .listening { return true }
        if case .done = state { return true }
        return false
    }

    var body: some View {
        // 0.4.5, his asks: nothing bold, no padding to speak of, lighter coloured waves.
        HStack(spacing: 6) {
            switch state {
            case .listening:
                if locked {
                    Image(systemName: "lock").font(.caption).foregroundStyle(.white)
                        .accessibilityLabel("Locked on")
                }
                // 0.10, his pick 4: two lines of live words (older dim above, newest bright below, fixed width),
                // and the style (blue) over the language (purple) as two small chips on the right.
                let lines = Joiner.twoLines(heard)
                LevelBars(level: level)
                VStack(alignment: .leading, spacing: 0) {
                    Text(heard.isEmpty ? "Listening…" : lines.older).font(.callout)
                        .foregroundStyle(.white.opacity(0.5)).lineLimit(1).minimumScaleFactor(0.85).truncationMode(.head)
                        .frame(height: 16, alignment: .leading)
                    Text(heard.isEmpty ? "click or press: ⇧ style · ⌃ language" : lines.newest).font(.callout)
                        .foregroundStyle(heard.isEmpty ? .white.opacity(0.5) : .white).lineLimit(1).truncationMode(.head)
                        .frame(height: 16, alignment: .leading)
                        .accessibilityIdentifier("pill.heard")
                }
                .frame(width: 230, alignment: .leading)
                VStack(spacing: 2) {
                    Button(action: onStyle) {
                        Text(style).foregroundStyle(Color(red: 0.62, green: 0.80, blue: 1.0))
                            .frame(maxWidth: .infinity)
                            .background(Color.blue.opacity(0.22), in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain).help("Change the style (⇧)")
                    .accessibilityIdentifier("pill.style")
                    // 0.12: a small pop-up with the three languages (no Auto) instead of cycling.
                    Menu {
                        ForEach(Language.allCases) { language in
                            Button("\(language.name)  ·  \(language.short)") { onPickLanguage(LanguageChoice(rawValue: language.rawValue) ?? .en) }
                        }
                    } label: {
                        Text(language).foregroundStyle(Color(red: 0.88, green: 0.70, blue: 0.98))
                            .frame(maxWidth: .infinity)
                            .background(Color.purple.opacity(0.22), in: RoundedRectangle(cornerRadius: 6))
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden)
                    .help("Choose the language (⌃)")
                    .accessibilityIdentifier("pill.language")
                }
                .font(.caption)
                .fixedSize()
            case .check(let step):
                // 0.20.2: the sound check in the pill — 2 s recording, play back, verdict; no window opens.
                switch step {
                case .recording:
                    LevelBars(level: level)
                    Text("Sound check — say something (2 s)").font(.callout).foregroundStyle(.white)
                case .playing:
                    Image(systemName: "speaker.wave.2.fill").font(.callout).foregroundStyle(.blue)
                    Text("Playing it back…").font(.callout).foregroundStyle(.white)
                case .verdict(let verdict):
                    Image(systemName: MicCard.symbol(verdict)).font(.callout).foregroundStyle(MicCard.tint(verdict))
                    Text(verdict.words).font(.callout).foregroundStyle(.white)
                }
            case .working:
                ProgressView().controlSize(.small).colorScheme(.dark)
                Text("Writing…").font(.callout).foregroundStyle(.white)
            case .note(let words):
                Text(words).font(.callout).foregroundStyle(.white)
            case .done(let words):
                // 0.15, his ask: after a dictation the pill keeps the two lines of text (so everything can be read),
                // with Undo and Fix as small icon buttons showing their keys, stacked on the right like the chips.
                // 0.20: "Typed in — stopped after 5 minutes" and "Took too long — …" are typed too; their words
                // take the top line, so the reason is seen.
                let typed = words != "Copied — press ⌘V"
                let lines = Joiner.twoLines(doneText)
                let top = words == "Typed in" ? lines.older : words
                Image(systemName: typed ? "checkmark" : "doc.on.clipboard").font(.callout)
                    .foregroundStyle(typed ? Color.green : Color.orange)
                    .accessibilityLabel(words)
                VStack(alignment: .leading, spacing: 0) {
                    Text(top).font(.callout)
                        .foregroundStyle(.white.opacity(0.5)).lineLimit(1).truncationMode(.head)
                        .frame(height: 16, alignment: .leading)
                    doneWords.frame(height: 16, alignment: .leading)
                }
                .frame(maxWidth: 230, alignment: .leading)
                VStack(spacing: 2) {
                    if canUndo {
                        Button(action: onUndo) {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.uturn.backward")
                                Text(PillKeys.undoLabel).foregroundStyle(.white.opacity(0.55))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PillFrameStyle()).help("Undo (\(PillKeys.undoLabel))")
                        .accessibilityLabel("Undo").accessibilityIdentifier("pill.undo")
                    }
                    Button(action: onFix) {
                        HStack(spacing: 4) {
                            Image(systemName: "pencil")
                            Text(PillKeys.fixLabel).foregroundStyle(.white.opacity(0.55))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PillFrameStyle()).help("Fix a word (\(PillKeys.fixLabel))")
                    .accessibilityLabel("Fix a word").accessibilityIdentifier("pill.fix")
                }
                .font(.caption)
                .fixedSize()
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
        .padding(.vertical, tall ? 5 : 0)
        .frame(minHeight: 26)
        .background(Color(white: 0.2), in: RoundedRectangle(cornerRadius: tall ? 14 : 13))
        .overlay(RoundedRectangle(cornerRadius: tall ? 14 : 13).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pill")
    }
}

extension PillView {
    /// 0.11: after a dictation the newest line of what was typed, each word a tap target that opens "Fix last dictation" with it picked.
    var doneWords: some View {
        let line = WordLearning.tokens(Joiner.twoLines(doneText).newest)
        let first = Joiner.newestLineStart(doneText)
        return HStack(spacing: 4) {
            ForEach(Array(line.enumerated()), id: \.offset) { offset, word in
                Button(word) { onWord(first + offset) }
                .buttonStyle(.plain).font(.callout).foregroundStyle(.white.opacity(0.85))
                    .help("Fix this word")
                    .accessibilityIdentifier("pill.word.\(first + offset)")
            }
        }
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

/// 0.15.1: quiet buttons on the pill (Undo, Fix): small, no fill, only a thin frame.
struct PillFrameStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.85))
            .padding(.horizontal, 6).padding(.vertical, 1)
            .background(.white.opacity(configuration.isPressed ? 0.15 : 0), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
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

/// Where the pill sits: its middle a quarter of the screen in from the left, 14 pt up (0.4.7).
/// 0.20: dragging the pill and Settings › Pill place are gone (dragging never worked well); an old saved place is forgotten.
enum PillPlace {
    static func forgetOldPlace() {
        UserDefaults.standard.removeObject(forKey: "pillPlaceX")
        UserDefaults.standard.removeObject(forKey: "pillPlaceY")
    }
    /// The pill's middle-bottom point on this screen area.
    static func anchor(in area: NSRect) -> NSPoint {
        NSPoint(x: area.minX + area.width * 0.25, y: area.minY + 14)
    }
}

/// 0.5 Pick 5: a quick preview of what is heard while you speak, from Apple's listener fed live from the microphone.
/// The finished text still comes from the full listening after you let go (it can differ).
@MainActor
final class LiveWords {
    private(set) var tail = ""
    var onChange: (() -> Void)?
    private var task: Task<Void, Never>?
    private var feed: AsyncStream<AnalyzerInput>.Continuation?
    private var converter: AVAudioConverter?
    private var format: AVAudioFormat?

    func start(language: Language, words: [String]) {
        stop()
        tail = ""
        let (stream, feed) = AsyncStream<AnalyzerInput>.makeStream()
        self.feed = feed
        task = Task { [weak self] in
            // The dictation listener (learns My words) when its pack is on this Mac, else the newer one (en, de).
            let wanted = Locale(identifier: language.localeID)
            var module: (any SpeechModule)?
            var results: AsyncThrowingStream<(String, Bool), Error>?
            if let locale = await DictationTranscriber.supportedLocale(equivalentTo: wanted) {
                let t = DictationTranscriber(locale: locale, contentHints: [], transcriptionOptions: [.punctuation],
                                             reportingOptions: [.volatileResults], attributeOptions: [])
                if await LiveWords.ready(t) {
                    module = t
                    results = AsyncThrowingStream { c in Task { do { for try await r in t.results { c.yield((String(r.text.characters), r.isFinal)) }; c.finish() } catch { c.finish(throwing: error) } } }
                }
            }
            if module == nil, let locale = await SpeechTranscriber.supportedLocale(equivalentTo: wanted) {
                let t = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
                if await LiveWords.ready(t) {
                    module = t
                    results = AsyncThrowingStream { c in Task { do { for try await r in t.results { c.yield((String(r.text.characters), r.isFinal)) }; c.finish() } catch { c.finish(throwing: error) } } }
                }
            }
            guard let module, let results,
                  let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) else { return }
            let analyzer = SpeechAnalyzer(modules: [module])
            if !words.isEmpty {
                let context = AnalysisContext()
                context.contextualStrings[.general] = words
                try? await analyzer.setContext(context)
            }
            await MainActor.run { self?.format = format }
            Recorder.soundTap = { buffer in Task { @MainActor in self?.take(buffer) } }
            try? await analyzer.start(inputSequence: stream)
            var done = ""
            do {
                for try await (part, isFinal) in results {
                    if isFinal { done += part }
                    let shown = isFinal ? done : done + part
                    await MainActor.run {
                        guard let self else { return }
                        self.tail = shown
                        self.onChange?()
                    }
                }
            } catch {}
            _ = analyzer
        }
    }

    /// 0.18.2: a pack that is on the Mac but not yet asked for by this app shows as "supported"; asking for it
    /// (no download when it is there) makes it usable. Before, the live words gave up and stayed empty.
    private static func ready(_ module: any SpeechModule) async -> Bool {
        let status = await AssetInventory.status(forModules: [module])
        if status == .installed { return true }
        guard status == .supported, let request = try? await AssetInventory.assetInstallationRequest(supporting: [module]) else { return false }
        try? await request.downloadAndInstall()
        return await AssetInventory.status(forModules: [module]) == .installed
    }

    func stop() {
        Recorder.soundTap = nil
        feed?.finish()
        feed = nil
        task?.cancel()
        task = nil
        converter = nil
        format = nil
        tail = ""
    }

    private func take(_ buffer: AVAudioPCMBuffer) {
        guard let feed, let format else { return }
        if buffer.format == format { feed.yield(AnalyzerInput(buffer: buffer)); return }
        if converter == nil || converter?.inputFormat != buffer.format { converter = AVAudioConverter(from: buffer.format, to: format) }
        guard let converter else { return }
        let ratio = format.sampleRate / buffer.format.sampleRate
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32) else { return }
        var given = false
        converter.convert(to: out, error: nil) { _, status in
            if given { status.pointee = .noDataNow; return nil }
            given = true
            status.pointee = .haveData
            return buffer
        }
        if out.frameLength > 0 { feed.yield(AnalyzerInput(buffer: out)) }
    }
}

/// The pill's own little window: floats over everything, never takes the keyboard. 0.5: exactly as big as the pill
/// (so it catches clicks only where it is drawn). 0.20: no longer dragged; always at `PillPlace`.
@MainActor
final class PillWindow {
    private var panel: NSPanel?
    private var host: NSHostingView<AnyView>?

    func show<Content: View>(_ content: Content, takesClicks: Bool = false) {
        let panel = self.panel ?? {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 200, height: 30), styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.level = .statusBar
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            p.hidesOnDeactivate = false
            self.panel = p
            return p
        }()
        panel.ignoresMouseEvents = false
        let view = AnyView(content)
        if let host { host.rootView = view } else {
            let host = NSHostingView(rootView: view)
            panel.contentView = host
            self.host = host
        }
        let size = host?.fittingSize ?? NSSize(width: 200, height: 30)
        var frame = panel.frame
        if let area = screenArea() {
            let anchor = PillPlace.anchor(in: area)
            frame = NSRect(x: anchor.x - size.width / 2, y: anchor.y, width: size.width, height: size.height)
        } else {
            frame.size = size
        }
        // 0.16.2: the window is moved or brought forward only when something really changed — before, every redraw
        // (up to 20 a second) asked the window server to place it again.
        if frame != panel.frame { panel.setFrame(frame, display: true) }
        // How solid the pill is (Settings › Pill see-through); 1 = solid.
        if panel.alphaValue != PillLook.solidity { panel.alphaValue = PillLook.solidity }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hide() { panel?.orderOut(nil) }

    /// 0.19: where the pill is on screen (the microphone pill sits just left of it).
    var frame: NSRect? { panel?.isVisible == true ? panel?.frame : nil }

    private func screenArea() -> NSRect? {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        return screen?.visibleFrame
    }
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
    /// 0.20 start-up check: what is missing (empty = all fine). Shown as an orange dot on the menu-bar mark and a
    /// "Needs a look" line in its menu. Changes only when the findings change (looked at every 3 seconds).
    @Published private(set) var needsALook: [String] = []

    private let dictation: Dictation
    private let store: Store
    private let tap = KeyTap()
    private let pill = PillWindow()
    private let panels = SmallPanels()
    private var pillTimer: DispatchWorkItem?
    private var gesture = KeyGesture()
    private var pendingStart: DispatchWorkItem?
    private var pillState: PillState?
    /// 0.24: when Escape last stopped a dictation (seconds since start-up; 0 = never).
    private(set) var escapeStoppedAt: TimeInterval = 0
    private var watchers: [Any] = []
    private var timer: Timer?
    /// 0.5: the last text typed — for the space before the next one (same app, within a minute) and for Undo.
    private var lastTyped: (app: String, at: Date)?
    private var undoCount = 0
    /// 0.13: the typed text can still be mended in place: its length, and which record it is. Ends when a key is pressed in another app.
    private var fixableCount = 0
    private var fixableEntry: UUID?
    /// 0.16.5: Save may try to mend whenever there is a last dictation: `TextMender` looks for it in the box you are
    /// writing in, so a key pressed since no longer blocks it. Before, any key anywhere (or a new start) blocked it silently.
    var canFixTyped: Bool { store.library.liveTexts.first != nil }
    /// The old way (0.13): delete the letters just typed and type again — only while nothing was typed since.
    private func canRetype(_ id: UUID) -> Bool { fixableCount > 0 && fixableEntry == id }
    let live = LiveWords()

    init(dictation: Dictation, store: Store) {
        self.dictation = dictation
        self.store = store
        holdKey = UserDefaults.standard.string(forKey: "holdKey").flatMap(HoldKey.init(rawValue:)) ?? .globe
        tap.holdKey = holdKey
    }

    func start() {
        guard !Launch.sample else { return }
        // 0.20: choices that no longer exist are forgotten.
        MicChoice.forgetSoundSettingsChoice()
        PillPlace.forgetOldPlace()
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
                self.lookAgain()
            }
        }
        announceSavedWords()
        watchMenus()
        // 0.20.2, his find: Sound check waited until the dictation and the pill were over, then opened the big
        // window — far too long, or it seemed not to work. Now it runs at once, in the pill.
        watchers.append(NotificationCenter.default.addObserver(forName: .micCheckWanted, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.soundCheckInPill() }
        })
        watchers.append(soundCheck.$phase.sink { [weak self] phase in
            DispatchQueue.main.async { self?.followSoundCheck(phase) }
        })
        watchers.append(soundCheck.$level.sink { [weak self] _ in
            DispatchQueue.main.async { if self?.pillState == .check(.recording) { self?.redrawPill() } }
        })
        // 0.18.2: each app must ask Apple for its language packs again after an update, even when the Mac has them.
        // This used to happen only when a window opened — and on the Mac it rarely does — so the live words in the
        // pill found no pack and stayed empty until the end. Now it happens at every start.
        Task { await dictation.checkLanguages(); lookAgain() }
        lookAgain()
        // The pill follows the dictation.
        watchers.append(dictation.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async { self?.redrawPill() }
        })
        // 0.16.2: the sound level changes 20 times a second; the pill's bars follow it at most 8 times a second.
        watchers.append(dictation.meter.objectWillChange
            .throttle(for: .milliseconds(125), scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] in
                DispatchQueue.main.async { if self?.pillState == .listening { self?.redrawPill() } }
            })
    }

    private var whisperReady: Bool { AppModel.shared.whisper.isReady }

    /// 0.20.2: the sound check in the pill. A dictation that is running stops and is thrown away (the list says so).
    private let soundCheck = MicTest()

    private func soundCheckInPill() {
        if dictation.isListening || pendingStart != nil {
            listenLimit?.cancel()
            listenLimit = nil
            pendingStart?.cancel()
            pendingStart = nil
            live.stop()
            gesture.timeUp()
            dictation.cancel()
        }
        micCheckWanted = false
        soundCheck.stop()
        // A moment for the dictation's microphone to let go, then the check records.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.soundCheck.start() }
    }

    private func followSoundCheck(_ phase: MicTest.Phase) {
        switch phase {
        case .idle: break
        case .recording: pillTimer?.cancel(); setPill(.check(.recording))
        case .playing: setPill(.check(.playing))
        case .done(let verdict): showFor(5, .check(.verdict(verdict)))
        case .failed(let why): showFor(5, .note(why))
        }
    }

    /// 0.20: the start-up check (also every 3 seconds, so the dot goes away as soon as the thing is given).
    private func lookAgain() {
        let candidates = dictation.language.candidates
        let notReady = candidates.filter { language in
            switch dictation.readiness[language] {
            case .needsDownload, .notOnThisDevice: return true
            default: return false   // ready, downloading, or not looked at yet
            }
        }
        // Under Automatic a language you do not use is no problem — only when none can listen. With Whisper ready,
        // Apple's language packs are not needed at all.
        let missing: [String]
        if whisperReady { missing = [] }
        else if candidates.count > 1 { missing = notReady.count == candidates.count ? ["No language"] : [] }
        else { missing = notReady.map(\.name) }
        let allowed = Permission.microphone.isGiven
        let findings = StartCheck.Findings(
            microphoneAllowed: allowed,
            microphoneFound: !allowed || !Recorder.microphones().isEmpty,
            keysWatched: watching && Permission.keys.isGiven,
            typingAllowed: Permission.insert.isGiven,
            languagesMissing: missing)
        let now = StartCheck.problems(findings)
        if now != needsALook { needsALook = now }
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
            // 0.5: a key pressed after a dictation means the owner typed on — Undo would delete the wrong letters.
            // 0.15.4: the pill's own keys (PillKeys: ⌃⌥Z, ⌃⌥Ä) are not "typing on": before, opening Fix by key wiped what Save needs to mend the text.
            let flags = NSEvent.modifierFlags
            let pillKey: Bool = { if case .done = pillState { return flags.contains(.control) && flags.contains(.option) && PillKeys.isPillKey(code) } else { return false } }()
            if !pillKey {
                if !NSApp.isActive, !gesture.isListening { fixableCount = 0 }
                if undoCount > 0, !gesture.isListening { undoCount = 0; if case .done = pillState { redrawPill() } }
            }
            guard gesture.isListening else { return }
            // 0.24: this Escape stops a dictation. The big window's own Escape (EscapeCloses) may see the same press
            // a moment later, when the app is idle again — the stamp tells it the press is already used.
            if code == 53 { escapeStoppedAt = ProcessInfo.processInfo.systemUptime }
            perform(gesture.handle(code == 53 ? .escape : .otherKey, at: now))
        case .combo(let code):
            // Only while the pill offers the buttons (the 6 seconds after a dictation).
            guard case .done = pillState else { return }
            if code == PillKeys.undo, undoCount > 0 { undoLast() } else if code == PillKeys.fix { showFix() }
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
                listenLimit?.cancel()
                listenLimit = nil
                live.stop()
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
        if soundCheck.isRunning { soundCheck.stop() }   // 0.20.2: a new dictation ends a sound check in the pill
        fixableCount = 0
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
                    startListenLimit()
                    // 0.5: the last words heard show in the pill while you speak (a preview).
                    let language = dictation.language.candidates.count == 1 ? dictation.language.candidates[0] : dictation.lastHeardLanguage
                    live.onChange = { [weak self] in self?.redrawPill() }
                    live.start(language: language, words: store.library.liveWords.map(\.text))
                }
            } else if case .failed(let why) = dictation.phase {
                note(why)
                dictation.clearFailure()
            }
        }
    }

    /// 0.20 never stuck: listening stops by itself after `StuckLimit.listening` seconds (also when locked on).
    private var listenLimit: DispatchWorkItem?
    private var listenStartedAt = Date()
    private var stoppedByLimit = false

    private func startListenLimit() {
        listenLimit?.cancel()
        listenStartedAt = Date()
        stoppedByLimit = false
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.dictation.isListening else { return }
            self.gesture.timeUp()
            self.stoppedByLimit = true
            self.deliver()
        }
        listenLimit = work
        DispatchQueue.main.asyncAfter(deadline: .now() + StuckLimit.listening, execute: work)
    }

    /// 0.20: which finish is running; a timer that fires for an older one does nothing.
    private var deliverRound = 0

    private func deliver() {
        listenLimit?.cancel()
        listenLimit = nil
        let liveText = live.tail
        live.stop()
        guard dictation.isListening else { setPill(nil); return }
        setPill(.working)
        let byLimit = stoppedByLimit
        stoppedByLimit = false
        deliverRound += 1
        let round = deliverRound
        // 0.20 never stuck: "Writing…" may take 15 s plus a quarter of the recording; then the live words are typed.
        let limit = StuckLimit.writing(seconds: Date().timeIntervalSince(listenStartedAt))
        DispatchQueue.main.asyncAfter(deadline: .now() + limit) { [weak self] in
            guard let self, self.deliverRound == round, self.pillState == .working,
                  self.dictation.phase == .working else { return }
            self.deliverRound += 1
            self.dictation.abandonFinish()
            if let entry = self.dictation.keepLive(liveText) {
                self.type(entry, done: "Took too long — typed the words seen while you spoke")
            } else {
                self.showFor(5, .note("Took too long — please try again"))
            }
        }
        Task {
            let entry = await dictation.finish(liveText: liveText)
            guard deliverRound == round else { return }   // the time limit already answered
            deliverRound += 1
            if let entry {
                type(entry, done: byLimit ? "Typed in — stopped after 5 minutes" : "Typed in")
            } else if case .failed(let why) = dictation.phase {
                note(why)
                dictation.clearFailure()
            } else {
                note("Nothing heard")
            }
        }
    }

    /// Types a finished text where the cursor is and shows the pill with Undo and Fix for 6 seconds.
    private func type(_ entry: TextEntry, done: String) {
        // 0.5: a space first when this continues the last dictation into the same app.
        let now = Date()
        // 0.21: the box is read only when the app in front is still the one the text goes to.
        let front = NSWorkspace.shared.frontmostApplication?.localizedName
        let before = front == entry.app ? TextMender.textBeforeCursor() : nil
        // 0.22: a capital only at the start of a sentence; the text kept in Texts changes with it, so Fix finds it.
        var entry = entry
        let adjusted = Capitals.adjust(entry.text, before: before, language: entry.language,
                                       keep: store.library.liveWords.map(\.text))
        if adjusted != entry.text { entry.text = adjusted; store.add(entry) }
        let space = Joiner.needsSpace(previousApp: lastTyped?.app, previousAt: lastTyped?.at, app: entry.app,
                                      now: now, text: entry.text, before: before?.last,
                                      on: UserDefaults.standard.object(forKey: Joiner.switchKey) as? Bool ?? true)
        let text = (space ? " " : "") + entry.text
        let typed = Inserter.insert(text)
        lastTyped = typed ? (entry.app, now) : nil
        undoCount = typed ? text.count : 0
        fixableCount = undoCount
        fixableEntry = typed ? entry.id : nil
        // 0.3.2: the pill stays a few seconds with "Fix a word" (0.5: and Undo), so a slip is mended at once.
        showFor(6, .done(typed ? done : "Copied — press ⌘V"))
    }

    // MARK: Pill

    // MARK: Small windows (0.3.2: AppKit panels, so the pill can open them too)

    func showFix(pick: Int? = nil) {
        setPill(nil)
        panels.showFix(store: store, pick: pick)
    }

    /// 0.5 Undo: deletes what was just typed; the text stays in History.
    func undoLast() {
        let count = undoCount
        undoCount = 0
        fixableCount = 0
        fixableEntry = nil
        lastTyped = nil
        setPill(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { Inserter.deleteBack(count) }
    }

    /// 0.13: Save in the Fix window also mends the typed text. 0.16.5: first it looks for the dictated text in the box
    /// you are writing in (Accessibility) and types the corrected text over it there; only if that box cannot be read
    /// does it fall back to deleting the letters it typed (only while nothing was typed since).
    func fixTyped(newText: String, learned: String? = nil) {
        guard var entry = store.library.liveTexts.first else { return }
        let old = entry.text
        let retype = canRetype(entry.id)
        let space = retype && fixableCount > old.count ? " " : ""
        entry.text = newText
        store.add(entry)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self else { return }
            guard !NSApp.isActive else { self.showFor(5, .note("Word saved. Click into your text and try again")); return }
            if TextMender.replace(old, with: newText) {
                self.fixableCount = 0
                self.undoCount = 0
                self.showFor(5, .done(WordLearning.pillText(learned: learned)))
                return
            }
            guard retype, self.fixableCount > 0 else {
                self.showFor(6, .note((learned.map { "Learned \($0). " } ?? "") + "Your text was not found — change it by hand"))
                return
            }
            let count = self.fixableCount
            Inserter.deleteBack(count)
            let typed = space + newText
            let ok = Inserter.insert(typed)
            self.fixableCount = ok ? typed.count : 0
            self.undoCount = self.fixableCount
            self.showFor(6, .done(ok ? WordLearning.pillText(learned: learned) : "Copied — press ⌘V"))
        }
    }

    /// 0.15.5: Fix with no word picked: the typed words go to the end of the text just dictated (same way as `fixTyped`).
    func appendTyped(_ extra: String) {
        guard var entry = store.library.liveTexts.first else { return }
        let old = entry.text
        let retype = canRetype(entry.id)
        let space = old.hasSuffix(" ") || old.hasSuffix("\n") ? "" : " "
        entry.text += space + extra
        store.add(entry)
        let typed = space + extra
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self else { return }
            guard !NSApp.isActive else { self.showFor(5, .note("Saved. Click into your text and try again")); return }
            if TextMender.append(typed, after: old) {
                self.fixableCount = 0
                self.undoCount = 0
                self.showFor(5, .done("Added"))
                return
            }
            guard retype, self.fixableCount > 0 else {
                self.showFor(6, .note("Saved. Your text was not found — add it by hand"))
                return
            }
            let ok = Inserter.insert(typed)
            self.fixableCount = ok ? self.fixableCount + typed.count : 0
            self.undoCount = self.fixableCount
            self.showFor(6, .done(ok ? "Added" : "Copied — press ⌘V"))
        }
    }

    func showAddWord() {
        panels.showAddWord(store: store)
    }

    /// The pill in a state for some seconds, then gone (unless something newer is showing by then).
    func showFor(_ seconds: Double, _ state: PillState) {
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

    /// 0.7: after a word is saved in a small window the pill says "Saved to My words" for 3 seconds.
    private func watchMenus() {
        let begin = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.menuOpen = true }
        }
        let end = NotificationCenter.default.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.menuOpen = false; self?.redrawPill() }
        }
        watchers.append(contentsOf: [begin, end])
    }

    private func announceSavedWords() {
        let token = NotificationCenter.default.addObserver(forName: .wordSavedFromPanel, object: nil, queue: .main) { [weak self] note in
            let word = (note.object as? String) ?? ""
            MainActor.assumeIsolated {
                self?.showFor(3, .note(word.isEmpty ? "Saved to My words" : "Saved to My words: \(word)"))
            }
        }
        watchers.append(token)
    }

    private func note(_ words: String) {
        setPill(.note(words))
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            if self?.pillState == .note(words) { self?.setPill(nil) }
        }
    }

    private func setPill(_ state: PillState?) {
        let wasListening = pillState == .listening
        pillState = state
        if state == .listening, !wasListening {
            // 0.19: which microphone this dictation listens with (0.19.3: the sign only, no name at the start).
            micInfo = MicPillInfo.now()

        } else if state != .listening {
            micInfo = nil
            micWide = false
        }
        if state == nil, micCheckWanted {
            micCheckWanted = false
            self.openMicCheck()
        }
        redrawPill()
    }

    /// 0.19: the small microphone pill left of the pill while listening.
    private let micPill = MicPillWindow()
    private var micInfo: MicPillInfo?
    private var micWide = false
    /// 0.19.2: opens the page Dictate and runs the Microphone card's sound check there.
    private func openMicCheck() {
        MicTest.startWhenShown = true
        AppModel.shared.router.part = .dictate
        NotificationCenter.default.post(name: .openMainWindow, object: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { NotificationCenter.default.post(name: .micCheckRun, object: nil) }
    }

    /// 0.19.1: Sound check was picked in the microphone pill's list; the Dictate page opens when the pill goes away.
    private var micCheckWanted = false

    private func redrawMicPill() {
        guard pillState == .listening, let micInfo, let beside = pill.frame else { micPill.hide(); return }
        micPill.show(MicPillView(info: micInfo, wide: micWide, onTap: { [weak self] in self?.micPill.showMenu() }), beside: beside)
    }

    /// 0.12: while the language pop-up (or any menu) is open the pill is not redrawn, or the live words would close it.
    private var menuOpen = false

    private func redrawPill() {
        guard !menuOpen else { return }
        guard let pillState else { pill.hide(); micPill.hide(); return }
        defer { redrawMicPill() }
        pill.show(PillView(state: pillState, level: pillState == .check(.recording) ? soundCheck.level : dictation.level, locked: dictation.locked,
                           language: dictation.language.short, style: dictation.style.name,
                           heard: live.tail, canUndo: undoCount > 0,
                           onFix: { [weak self] in self?.showFix() },
                           onUndo: { [weak self] in self?.undoLast() },
                           onAllow: { [weak self] in
                               if case .missing(let permission) = self?.pillState { permission.ask() }
                               self?.setPill(nil)
                           },
                           onStyle: { [weak self] in if let self { self.dictation.style = self.dictation.style.next } },
                           onPickLanguage: { [weak self] choice in self?.dictation.language = choice },
                           doneText: { if case .done = pillState { return store.library.liveTexts.first?.text ?? "" } else { return "" } }(),
                           onWord: { [weak self] index in self?.showFix(pick: index) }),
                  takesClicks: pillState.takesClicks || pillState == .listening)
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
            EscapeCloses.install()            // 0.24: Escape closes the big window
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
