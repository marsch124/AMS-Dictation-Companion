#if os(macOS)
import SwiftUI
import AppKit
import AVFoundation
import DictationCore

/// 0.19: the small microphone pill left of the pill while you dictate — which microphone listens.
/// The pill itself is unchanged; this one lives in its own little window (`MicPillWindow`).
struct MicPillInfo: Equatable {
    let symbol: String
    let name: String
    /// Listening with another microphone than the one picked by hand (it is not connected): orange, name stays.
    let notYourPick: Bool

    /// The microphone this dictation listens with, as the recorder picks it.
    static func now() -> MicPillInfo? {
        if Launch.sample { return MicPillInfo(symbol: "laptopcomputer", name: "MacBook Pro mic", notYourPick: false) }
        guard let used = Recorder.device() else { return nil }
        let choice = UserDefaults.standard.string(forKey: "microphone") ?? MicChoice.builtIn.rawValue
        return MicPillInfo(symbol: Recorder.symbol(used), name: MicPick.shortName(used.localizedName),
                           notYourPick: MicPick.isNotYourPick(choice: choice,
                                                              chosenID: UserDefaults.standard.string(forKey: MicChoice.chosenKey),
                                                              usedID: used.uniqueID))
    }
}

struct MicPillView: View {
    let info: MicPillInfo
    /// The first 1.5 seconds: sign and name; then the sign only (the name stays when it is not your pick).
    let wide: Bool
    let onTap: () -> Void

    static let warningBack = Color(red: 0.39, green: 0.22, blue: 0.02)
    static let warningText = Color(red: 0.98, green: 0.78, blue: 0.46)

    var body: some View {
        // 0.19.3, his ask: no name at the start any more — only the sign; the name shows only when it is not your pick.
        let named = info.notYourPick
        Button(action: onTap) {
            HStack(spacing: 4) {
                Image(systemName: info.symbol).font(.system(size: 12, weight: .semibold))
                if named {
                    Text(info.notYourPick ? "\(info.name) — not your pick" : info.name)
                        .font(.caption.weight(.medium)).lineLimit(1).fixedSize()
                }
            }
            .foregroundStyle(info.notYourPick ? MicPillView.warningText : .white)
            .padding(.horizontal, named ? 7 : 0)
            .frame(width: named ? nil : 22, height: 22)
            // 0.19.1, his ask: see-through, so it stays quiet beside the pill; the sign itself stays solid.
            .background((info.notYourPick ? MicPillView.warningBack : Color(white: 0.2)).opacity(info.notYourPick ? 0.75 : 0.5), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("The microphone that listens — click to switch")
        .accessibilityIdentifier("micPill")
        .accessibilityLabel("Microphone: \(info.name)\(info.notYourPick ? ", not your pick" : ""). Click to switch.")
        .animation(.easeOut(duration: 0.2), value: named)
    }
}

/// The microphone pill's own window, kept just left of the pill.
@MainActor
final class MicPillWindow {
    private var panel: NSPanel?
    private var host: NSHostingView<MicPillView>?
    private let target = MicMenuTarget()

    func show(_ view: MicPillView, beside pill: NSRect) {
        let panel = self.panel ?? {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 30, height: 26), styleMask: [.borderless, .nonactivatingPanel],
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
        if let host { host.rootView = view } else {
            let host = NSHostingView(rootView: view)
            panel.contentView = host
            self.host = host
        }
        let size = host?.fittingSize ?? NSSize(width: 22, height: 22)
        let frame = NSRect(x: (pill.minX - 4 - size.width).rounded(), y: (pill.midY - size.height / 2).rounded(),
                           width: size.width, height: size.height)
        if frame != panel.frame { panel.setFrame(frame, display: true) }
        if panel.alphaValue != PillLook.solidity { panel.alphaValue = PillLook.solidity }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hide() { panel?.orderOut(nil) }

    /// The list of microphones under the small pill; a click picks one for the next dictation.
    func showMenu() {
        guard let host else { return }
        let menu = NSMenu()
        let used = Recorder.device()?.uniqueID
        let switchHead = NSMenuItem(title: "Switch microphone — from the next dictation", action: nil, keyEquivalent: "")
        switchHead.isEnabled = false
        menu.addItem(switchHead)
        for mic in Recorder.microphones() {
            let item = NSMenuItem(title: mic.localizedName, action: #selector(MicMenuTarget.pick(_:)), keyEquivalent: "")
            item.target = target
            item.representedObject = [mic.uniqueID, Recorder.isBuiltIn(mic) ? "builtIn" : "device"]
            item.image = NSImage(systemSymbolName: Recorder.symbol(mic), accessibilityDescription: nil)
            item.state = mic.uniqueID == used ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let check = NSMenuItem(title: "Sound check, 2 seconds — runs after this dictation", action: #selector(MicMenuTarget.soundCheck(_:)), keyEquivalent: "")
        check.target = target
        check.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: nil)
        menu.addItem(check)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: host.bounds.height + 4), in: host)
    }
}

extension Notification.Name {
    static let micCheckWanted = Notification.Name("AMSDictationMicCheckWanted")
    /// 0.19.2: the page Dictate is open; the Microphone card runs its sound check now.
    static let micCheckRun = Notification.Name("AMSDictationMicCheckRun")
}

/// Stores a microphone picked in the small pill's list — the same keys the Microphone card uses.
final class MicMenuTarget: NSObject {
    /// 0.19.1: the Microphone card (with its 2-second sound check) opens once this dictation is over —
    /// opening it at once would take the keyboard away from the app the text goes into.
    @objc func soundCheck(_ item: NSMenuItem) {
        NotificationCenter.default.post(name: .micCheckWanted, object: nil)
    }

    @objc func pick(_ item: NSMenuItem) {
        guard let pair = item.representedObject as? [String], pair.count == 2 else { return }
        if pair[1] == "builtIn" {
            UserDefaults.standard.set(MicChoice.builtIn.rawValue, forKey: "microphone")
        } else {
            UserDefaults.standard.set(pair[0], forKey: MicChoice.chosenKey)
            UserDefaults.standard.set(MicChoice.device.rawValue, forKey: "microphone")
        }
    }
}
#endif
