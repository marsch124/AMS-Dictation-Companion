import UIKit
import SwiftUI
import DictationCore

/// The microphone keyboard (0.4, his look pick 4): one big microphone, the style, delete, space, return, and the globe.
/// Apple does not let a keyboard use the microphone, so the microphone opens AMS Dictation, which listens and leaves
/// the text in the shared keychain item; when the owner comes back the keyboard puts it in by itself.
final class KeyboardViewController: UIInputViewController {
    private let state = KeyboardState()

    override func viewDidLoad() {
        super.viewDidLoad()
        state.style = Style(rawValue: UserDefaults.standard.string(forKey: "keyboardStyle") ?? "") ?? .tidied
        state.actions = KeyboardActions(
            dictate: { [weak self] in self?.openApp() },
            nextStyle: { [weak self] in self?.nextStyle() },
            delete: { [weak self] in self?.textDocumentProxy.deleteBackward() },
            space: { [weak self] in self?.textDocumentProxy.insertText(" ") },
            enter: { [weak self] in self?.textDocumentProxy.insertText("\n") })
        let host = UIHostingController(rootView: KeyboardView(state: state, globe: { [weak self] in
            guard let self else { return AnyView(EmptyView()) }
            return AnyView(GlobeKey(controller: self))
        }))
        host.view.backgroundColor = .clear
        host.sizingOptions = [.intrinsicContentSize]
        addChild(host)
        view.addSubview(host.view)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            view.heightAnchor.constraint(equalToConstant: 250),
        ])
        host.didMove(toParent: self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        refresh()
    }

    /// Puts a waiting text in (once) and updates what the keyboard says.
    private func refresh() {
        state.fullAccess = hasFullAccess
        state.showsGlobe = needsInputModeSwitchKey
        guard hasFullAccess, let handoff = HandoffBox.take() else { return }
        textDocumentProxy.insertText(handoff.text)
        state.note = "Put in ✓"
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.state.note = nil }
    }

    private func nextStyle() {
        let all = Style.allCases
        let index = all.firstIndex(of: state.style) ?? 0
        state.style = all[(index + 1) % all.count]
        UserDefaults.standard.set(state.style.rawValue, forKey: "keyboardStyle")
    }

    /// A keyboard has no UIApplication.shared; the app object is found up the responder chain and asked to open the link.
    private func openApp() {
        guard hasFullAccess else { state.note = "Turn on Allow Full Access first"; return }
        let url = KeyboardHandoff.link(style: state.style)
        var responder: UIResponder? = self
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        while let current = responder {
            if current is UIApplication, current.responds(to: selector) {
                typealias Open = @convention(c) (AnyObject, Selector, URL, NSDictionary, ((Bool) -> Void)?) -> Void
                let open = unsafeBitCast(current.method(for: selector), to: Open.self)
                open(current, selector, url, NSDictionary(), nil)
                return
            }
            responder = current.next
        }
        state.note = "Open AMS Dictation to dictate"
    }
}

/// Apple's own globe key: tap = next keyboard, hold = the list of keyboards.
struct GlobeKey: UIViewRepresentable {
    let controller: UIInputViewController
    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "globe"), for: .normal)
        button.tintColor = .label
        button.backgroundColor = UIColor.secondarySystemFill
        button.layer.cornerRadius = 8
        button.accessibilityLabel = "Next keyboard"
        button.addTarget(controller, action: #selector(UIInputViewController.handleInputModeList(from:with:)), for: .allTouchEvents)
        return button
    }
    func updateUIView(_ uiView: UIButton, context: Context) {}
}
