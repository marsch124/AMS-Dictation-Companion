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
            VStack(alignment: .leading, spacing: 10) {
                #if os(macOS)
                if !(Launch.sample && Launch.args.contains("-micCard")) { needsALook; macCard }
                #endif
                // `-micCard` (with `-sample`): only the Microphone card, for its guide picture.
                if Launch.sample, Launch.args.contains("-micCard") {
                    MicCard()
                } else {
                    here
                    MicCard()
                }
            }
            .padding(12)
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
    /// 0.20.1, his ask: the same orange "Needs a look" lines as at the top of the menu-bar menu (the start-up check).
    @ViewBuilder
    private var needsALook: some View {
        let lines = Launch.args.contains("-needsALook") ? ["German is not on this Mac yet"] : mac.needsALook
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(lines, id: \.self) { line in
                    Label("Needs a look: \(line)", systemImage: "exclamationmark.circle.fill")
                        .foregroundStyle(.orange)
                }
            }
            .font(.callout.weight(.medium))
            .accessibilityIdentifier("dictate.needsALook")
        }
    }

    private var macCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            PartHeading(text: "In any app", colour: colour)
            Text("Hold \(mac.holdKey.short) and speak. Let go, and the text lands where your cursor is.")
            Text("Tap the key twice to lock it on for a long text; tap once more to stop. Escape cancels. While it listens, this pill shows at the bottom of your screen:")
                .font(.subheadline).foregroundStyle(.secondary)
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
            HStack(spacing: 6) {
                // 0.19: the small microphone pill sits left of the pill while listening.
                if demoState == .listening {
                    MicPillView(info: MicPillInfo(symbol: Launch.pillDemo == "micwrong" ? "headphones" : "laptopcomputer",
                                                  name: Launch.pillDemo == "micwrong" ? "AirPods Max" : "MacBook Pro mic",
                                                  notYourPick: Launch.pillDemo == "micwrong"),
                                wide: Launch.pillDemo == "micname", onTap: {})
                }
                PillView(state: demoState, level: 0.7, locked: Launch.pillDemo == "locked",
                         language: dictation.language.short, style: Style.polite.name,
                         heard: Launch.pillDemo == "heard" ? "…vi ses på Brixtorp i morgon klockan åtta" : "",
                         canUndo: Launch.pillDemo == "done",
                         doneText: Launch.pillDemo == "done" ? "Thanks for the update, I will look at it tomorrow" : "")
            }
        }
        .padding(10)
        .background(colour.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("macCard")
    }

    private var demoState: PillState {
        switch Launch.pillDemo {
        case "working": return .working
        case "copied": return .note("Copied — press ⌘V")
        case "done": return .done("Typed in")
        case "check": return .check(.recording)
        case "checkdone": return .check(.verdict(.clear))
        case "missing": return .missing(.keys)
        default: return .listening
        }
    }
    #endif

    // MARK: Dictate on this page

    private var here: some View {
        VStack(alignment: .leading, spacing: 8) {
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
            // 0.17.1, his ask: the whole page on one screen — small button, Copy and Share on the same row.
            HStack(spacing: 12) {
                micButton
                VStack(alignment: .leading, spacing: 1) {
                    Text(stateTitle).font(.headline)
                    Text(stateHint).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                copyShare
            }
            TextEditor(text: $text)
                .font(.body)
                .frame(height: 40)
                .padding(4)
                .scrollContentBackground(.hidden)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Your text appears here.").foregroundStyle(.tertiary).padding(.horizontal, 9).padding(.vertical, 12)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityIdentifier("resultText")
        }
    }

    private var copyShare: some View {
        HStack(spacing: 8) {
            Button {
                copy(text)
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
            } label: {
                Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(MainButtonStyle(colour: colour))
            .accessibilityIdentifier("copyText")
            ShareLink(item: text) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(SideButtonStyle(colour: colour))
            .accessibilityIdentifier("shareText")
        }
        .opacity(text.isEmpty ? 0.45 : 1)
        .allowsHitTesting(!text.isEmpty)
    }

    private var micButton: some View {
        Button {
            Task { await toggle() }
        } label: {
            ZStack {
                Circle().fill(dictation.isListening ? Color.red : colour)
                if dictation.isListening {
                    LevelRing(meter: dictation.meter)
                    Image(systemName: "stop.fill").font(.title3).foregroundStyle(.white)
                } else if dictation.phase == .working {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "mic.fill").font(.title2).foregroundStyle(.white)
                }
            }
            .frame(width: 52, height: 52)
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

    /// 0.20.1, his ask: the page's own button has the same limits as the hold key — listening stops after 5 minutes,
    /// and "A moment." gives up after 15 s plus a quarter of the recording (`Dictation.finishWithinLimit`).
    private func toggle() async {
        switch dictation.phase {
        case .listening:
            if let entry = await dictation.finishWithinLimit() { text = entry.text }
        case .working:
            break
        case .idle, .failed:
            dictation.clearFailure()
            await dictation.start(style: pageStyle, stopsBySelf: { entry in if let entry { text = entry.text } })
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
