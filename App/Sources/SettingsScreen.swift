import SwiftUI
import DictationCore

/// Settings: how you dictate, the languages on this device, what the Mac must allow,
/// where the data is kept, and the two pages every AMS app has: How it works and What's new.
struct SettingsScreen: View {
    @EnvironmentObject private var dictation: Dictation
    @EnvironmentObject private var store: Store
    #if os(macOS)
    @EnvironmentObject private var mac: MacController
    #endif

    private let colour = Part.dictate.colour

    var body: some View {
        Form {
            Section("Dictating") {
                Picker("Language", selection: $dictation.language) {
                    ForEach(LanguageChoice.allCases) { Text($0.name).tag($0) }
                }
                .accessibilityIdentifier("settings.language")
                Text("Automatic listens in all three and keeps the one that fits. One language per dictation.")
                    .font(.footnote).foregroundStyle(.secondary)
                #if os(macOS)
                Picker("Hold key", selection: $mac.holdKey) {
                    ForEach(HoldKey.allCases) { Text($0.name).tag($0) }
                }
                .accessibilityIdentifier("settings.holdKey")
                if mac.holdKey == .globe {
                    Text("If the emoji list opens when you press the Globe key: in System Settings › Keyboard, set the Globe key to Do Nothing.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Picker("Microphone", selection: $microphone) {
                    ForEach(MicChoice.allCases) { Text($0.name).tag($0.rawValue) }
                }
                .accessibilityIdentifier("settings.microphone")
                Text(microphoneNote)
                    .font(.footnote).foregroundStyle(.secondary)
                Toggle("Start when the Mac starts", isOn: Binding(get: { mac.startsAtLogin }, set: { mac.setStartsAtLogin($0) }))
                    .accessibilityIdentifier("settings.login")
                #endif
            }

            Section("Languages on this device") {
                ForEach(Language.allCases) { language in
                    HStack(spacing: 8) {
                        Text(language.name)
                        Spacer(minLength: 4)
                        switch dictation.readiness[language] {
                        case .ready:
                            Label("Ready", systemImage: "checkmark").foregroundStyle(.green).labelStyle(.titleAndIcon)
                        case .needsDownload:
                            Circle().fill(.orange).frame(width: 8, height: 8).accessibilityLabel("Missing")
                            Button("Get language pack") { Task { await dictation.fetch(language) } }
                                .buttonStyle(SideButtonStyle(colour: Part.settings.colour))
                                .accessibilityIdentifier("settings.get." + language.rawValue)
                        case .downloading:
                            ProgressView().controlSize(.small)
                            Text("Fetching…").foregroundStyle(.secondary)
                        case .notOnThisDevice:
                            Text("Not on this device").foregroundStyle(.secondary)
                        case nil:
                            Text("Checking…").foregroundStyle(.secondary)
                        }
                    }
                }
                HStack {
                    Text("Tidying with Apple's writing help")
                    Spacer(minLength: 4)
                    if Tidier.isAvailable || Launch.sample {
                        Label("Ready", systemImage: "checkmark").foregroundStyle(.green).labelStyle(.titleAndIcon)
                    } else {
                        Text("Off — tidying by rule only").foregroundStyle(.secondary)
                    }
                }
                Text("Apple fetches a language pack once and keeps it up to date. Listening and tidying happen on this device.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            #if os(macOS)
            Section("What the Mac must allow") {
                ForEach(Permission.allCases) { permission in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(permission.title)
                            Text(permission.why).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        if permission.isGiven || Launch.sample {
                            Label("Allowed", systemImage: "checkmark").foregroundStyle(.green).labelStyle(.titleAndIcon)
                        } else {
                            Circle().fill(.orange).frame(width: 8, height: 8).accessibilityLabel("Missing")
                            Button("Allow") { permission.ask() }
                                .buttonStyle(SideButtonStyle(colour: Part.settings.colour))
                                .accessibilityIdentifier("settings.allow." + permission.rawValue)
                        }
                    }
                }
                .id(mac.permissionsChecked)
                Text("Without Accessibility the text is put on the clipboard and you press ⌘V yourself.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            #endif

            Section("Your words and texts") {
                HStack {
                    Text("Kept")
                    Spacer(minLength: 4)
                    Text(store.usesICloud ? "In iCloud, on all your devices" : "On this device only (iCloud is off)")
                        .foregroundStyle(.secondary)
                }
                Text("Texts stay for \(Keep.days) days. Your voice is never kept and nothing is sent to the internet.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            Section("About") {
                NavigationLink(value: "guide") { Label("How it works", systemImage: "questionmark.circle") }
                    .accessibilityIdentifier("settings.guide")
                NavigationLink(value: "news") { Label("What's new", systemImage: "sparkles") }
                    .accessibilityIdentifier("settings.news")
                HStack {
                    Text("Version")
                    Spacer(minLength: 4)
                    Text(version).foregroundStyle(.secondary).accessibilityIdentifier("settings.version")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(Part.settings.title)
        .navigationDestination(for: String.self) { page in
            if page == "news" { WhatsNewView().navigationTitle("What's new") } else { HowItWorksView().navigationTitle("How it works") }
        }
        .task { await dictation.checkLanguages() }
        .onAppear {
            // `-show guide` / `-show news` opens that page straight away (pictures and screen tests).
            if let page = Launch.show, !opened { opened = true; pending = page }
        }
        .navigationDestination(item: $pending) { page in
            if page == "news" { WhatsNewView().navigationTitle("What's new") } else { HowItWorksView().navigationTitle("How it works") }
        }
        .accessibilityIdentifier("settingsScreen")
    }

    #if os(macOS)
    @AppStorage("microphone") private var microphone = MicChoice.builtIn.rawValue

    /// Which microphone is really used, and why the Mac's own one is the default.
    private var microphoneNote: String {
        let name = Recorder.device(for: MicChoice(rawValue: microphone) ?? .builtIn)?.localizedName ?? "none found"
        if microphone == MicChoice.builtIn.rawValue {
            return "Now: \(name). It starts at once; AirPods and other headsets need about 3 seconds to switch on, and the first words get lost."
        }
        return "Now: \(name). A headset needs about 3 seconds to switch on: wait a moment before you speak."
    }
    #endif

    @State private var opened = false
    @State private var pending: String?

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}
