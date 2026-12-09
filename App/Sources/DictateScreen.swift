import SwiftUI
import DictationCore

/// The first page. On the Mac it says how the hold key works and what is still missing;
/// on every device it has a microphone button to dictate right here, with Copy and Share.
struct DictateScreen: View {
    @EnvironmentObject private var dictation: Dictation
    @EnvironmentObject private var store: Store
    #if os(macOS)
    @EnvironmentObject private var mac: MacController
    #endif
    @AppStorage("pageStyle") private var pageStyleRaw = Style.tidied.rawValue
    @State private var text = ""
    @State private var copied = false

    private let colour = Part.dictate.colour
    private var pageStyle: Style { Style(rawValue: pageStyleRaw) ?? .tidied }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                #if os(macOS)
                if !(Launch.sample && Launch.args.contains("-micCard")) { macCard }
                #endif
                // `-micCard` (with `-sample`): only the Microphone card, for its guide picture.
                if Launch.sample, Launch.args.contains("-micCard") {
                    MicCard()
                } else {
                    here
                    MicCard()
                }
            }
            .padding(14)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(Part.dictate.title)
        .onAppear {
            text = dictation.latest?.text ?? ""
            // `-listening` (with `-sample`): shows the page while it listens, for pictures.
            if Launch.sample, Launch.args.contains("-listening") { Task { await dictation.start(style: pageStyle) } }
        }
        .accessibilityIdentifier("dictateScreen")
    }

    // MARK: The Mac's hold key

    #if os(macOS)
    private var macCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            PartHeading(text: "In any app", colour: colour)
            Text("Hold \(mac.holdKey.short) and speak. Let go, and the text lands where your cursor is.")
            Text("Tap the key twice to lock it on for a long text; tap once more to stop. Escape cancels.")
                .foregroundStyle(.secondary)
            let missing = Launch.sample ? [] : Permission.allCases.filter { !$0.isGiven }
            if !missing.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(missing) { permission in
                        HStack(spacing: 8) {
                            Circle().fill(.orange).frame(width: 8, height: 8).accessibilityLabel("Missing")
                            Text(permission.title).fontWeight(.semibold)
                            Text(permission.why).foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            Button("Allow") { permission.ask() }
                                .buttonStyle(SideButtonStyle(colour: colour))
                                .accessibilityIdentifier("allow." + permission.rawValue)
                        }
                    }
                }
                .padding(.top, 2)
                .id(mac.permissionsChecked)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("While it listens, this pill shows at the bottom of your screen, left of the middle:")
                    .font(.footnote).foregroundStyle(.secondary)
                PillView(state: demoState, level: 0.7, locked: Launch.pillDemo == "locked",
                         language: dictation.language.short, style: Style.polite.name,
                         heard: Launch.pillDemo == "heard" ? "…vi ses på Brixtorp i morgon klockan åtta" : "",
                         canUndo: Launch.pillDemo == "done",
                         doneText: Launch.pillDemo == "done" ? "Thanks for the update, I will look at it tomorrow" : "")
            }
            .padding(.top, 4)
        }
        .padding(12)
        .background(colour.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("macCard")
    }

    private var demoState: PillState {
        switch Launch.pillDemo {
        case "working": return .working
        case "copied": return .note("Copied — press ⌘V")
        case "done": return .done("Typed in")
        case "missing": return .missing(.keys)
        default: return .listening
        }
    }
    #endif

    // MARK: Dictate on this page

    private var here: some View {
        VStack(alignment: .leading, spacing: 10) {
            #if os(macOS)
            PartHeading(text: "Or dictate here", colour: colour)
            #endif
            HStack(spacing: 10) {
                Picker("Language", selection: $dictation.language) {
                    ForEach(LanguageChoice.allCases) { Text($0 == .auto ? "Auto" : $0.short).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityIdentifier("languagePicker")
                Picker("Style", selection: $pageStyleRaw) {
                    ForEach(Style.allCases) { Label($0.name, systemImage: $0.symbol).tag($0.rawValue) }
                }
                .pickerStyle(.menu)
                .fixedSize()
                .accessibilityIdentifier("stylePicker")
            }
            languageNote
            HStack(spacing: 14) {
                micButton
                VStack(alignment: .leading, spacing: 2) {
                    Text(stateTitle).font(.headline)
                    Text(stateHint).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 2)
            TextEditor(text: $text)
                .font(.body)
                .frame(minHeight: 130)
                .padding(6)
                .scrollContentBackground(.hidden)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Your text appears here.").foregroundStyle(.tertiary).padding(.horizontal, 11).padding(.vertical, 14)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityIdentifier("resultText")
            HStack(spacing: 10) {
                Button {
                    copy(text)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc").frame(maxWidth: .infinity)
                }
                .buttonStyle(MainButtonStyle(colour: colour))
                .accessibilityIdentifier("copyText")
                ShareLink(item: text) {
                    Label("Share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                }
                .buttonStyle(SideButtonStyle(colour: colour))
                .accessibilityIdentifier("shareText")
            }
            .opacity(text.isEmpty ? 0.45 : 1)
            .allowsHitTesting(!text.isEmpty)
            Text("Everything happens on this device. Your voice is never kept.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var micButton: some View {
        Button {
            Task { await toggle() }
        } label: {
            ZStack {
                Circle().fill(dictation.isListening ? Color.red : colour)
                if dictation.isListening {
                    LevelRing(meter: dictation.meter)
                    Image(systemName: "stop.fill").font(.title2).foregroundStyle(.white)
                } else if dictation.phase == .working {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "mic.fill").font(.title).foregroundStyle(.white)
                }
            }
            .frame(width: 76, height: 76)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dictation.isListening ? "Stop" : "Start dictating")
        .accessibilityIdentifier("micButton")
    }

    private var stateTitle: String {
        switch dictation.phase {
        case .idle: return "Tap to start"
        case .listening: return "Listening…"
        case .working: return "Writing…"
        case .failed(let why): return why
        }
    }

    private var stateHint: String {
        switch dictation.phase {
        case .idle: return "Tap again when you are done."
        case .listening: return "Tap the red button to stop."
        case .working: return "A moment."
        case .failed: return "Tap to try again."
        }
    }

    /// Says so when the chosen language still needs Apple's language pack.
    @ViewBuilder
    private var languageNote: some View {
        let missing = dictation.language.candidates.filter { dictation.readiness[$0] == .needsDownload || dictation.readiness[$0] == .downloading }
        if let first = missing.first {
            HStack(spacing: 8) {
                Circle().fill(.orange).frame(width: 8, height: 8).accessibilityLabel("Missing")
                if dictation.readiness[first] == .downloading {
                    Text("Fetching Apple's language pack for \(first.name)…").font(.footnote)
                    ProgressView().controlSize(.small)
                } else {
                    Text("\(first.name) needs Apple's language pack, once.").font(.footnote)
                    Button("Get it") { Task { await dictation.fetch(first) } }
                        .buttonStyle(SideButtonStyle(colour: colour))
                        .accessibilityIdentifier("getLanguage")
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func toggle() async {
        switch dictation.phase {
        case .listening:
            if let entry = await dictation.finish() { text = entry.text }
        case .working:
            break
        case .idle, .failed:
            dictation.clearFailure()
            await dictation.start(style: pageStyle)
        }
    }

    private func copy(_ words: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(words, forType: .string)
        #else
        UIPasteboard.general.string = words
        #endif
    }
}


/// 0.16.2: the ring that follows the voice — the only part that redraws with the sound level.
private struct LevelRing: View {
    @ObservedObject var meter: LevelMeter
    var body: some View {
        Circle().strokeBorder(.white.opacity(0.55), lineWidth: 3 + 7 * CGFloat(meter.level))
    }
}
