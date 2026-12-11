import SwiftUI
import AVFoundation
import DictationCore
#if os(macOS)
import CoreAudio
#endif

/// 0.17, his ask "a mic test, like AMS Mic Check": records 2 seconds with the microphone Dictation uses,
/// plays it back, and says what it heard. The recording is removed right after.
@MainActor
final class MicTest: NSObject, ObservableObject {
    enum Phase: Equatable { case idle, recording, playing, done(MicPick.Verdict), failed(String) }

    @Published private(set) var phase: Phase = .idle
    /// 0…1 while recording; updated at most 10 times a second.
    @Published private(set) var level: Float = 0

    static let seconds: Double = 2
    /// 0.19.2: set by the microphone pill's Sound check; the Microphone card starts the check when it shows.
    static var startWhenShown = false
    private var recorder: Recorder?
    private var player: AVAudioPlayer?
    private var round = 0
    private var lastLevel = Date.distantPast

    var isRunning: Bool { phase == .recording || phase == .playing }

    func start() {
        guard !isRunning else { return }
        round += 1
        let mine = round
        Task {
            guard await Dictation.microphoneAllowed() else {
                if mine == round { phase = .failed("The microphone is not allowed. Turn it on in Settings.") }
                return
            }
            guard mine == round else { return }
            let recorder = Recorder()
            recorder.onLevel = { [weak self] value in
                Task { @MainActor in self?.show(value) }
            }
            do { try recorder.start() } catch {
                if mine == round { phase = .failed("The microphone could not start.") }
                return
            }
            self.recorder = recorder
            level = 0
            phase = .recording
            try? await Task.sleep(for: .seconds(MicTest.seconds))
            guard mine == round, phase == .recording else { return }
            self.recorder = nil
            let url = await recorder.stop()
            guard mine == round else { Recorder.remove(url); return }
            level = 0
            let verdict = MicPick.verdict(peak: recorder.peak)
            guard verdict != .silent, let url, play(url) else {
                Recorder.remove(url)
                phase = .done(verdict)
                return
            }
            phase = .playing
            try? await Task.sleep(for: .seconds(MicTest.seconds + 0.3))
            finishPlaying(url, round: mine, verdict: verdict)
        }
    }

    func stop() {
        round += 1
        if let recorder {
            self.recorder = nil
            Task { Recorder.remove(await recorder.stop()) }
        }
        player?.stop()
        player = nil
        level = 0
        phase = .idle
    }

    private func show(_ value: Float) {
        guard phase == .recording, Date().timeIntervalSince(lastLevel) > 0.1 else { return }
        lastLevel = Date()
        level = value
    }

    private func play(_ url: URL) -> Bool {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return false }
        self.player = player
        return player.play()
    }

    private func finishPlaying(_ url: URL, round mine: Int, verdict: MicPick.Verdict) {
        Recorder.remove(url)
        guard mine == round else { return }   // stopped, or a newer check runs: leave its player alone
        player?.stop()
        player = nil
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
        phase = .done(verdict)
    }
}

/// 0.17: the Microphone card on the Dictate page (and its list in Settings on the Mac).
struct MicCard: View {
    @EnvironmentObject private var dictation: Dictation
    @StateObject private var test = MicTest()
    @State private var refusal: String?

    static let colour = Color.orange

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            PartHeading(text: "Microphone", colour: MicCard.colour)
            #if os(macOS)
            MicList(withNote: false)
            MicVolumeRow()
            #else
            HStack(spacing: 8) {
                Image(systemName: "mic").foregroundStyle(MicCard.colour)
                Text("Speaks into: \(MicCard.phoneInputName)")
            }
            #endif
            // 0.17.1: result and button on one row, so the page fits without scrolling.
            HStack(spacing: 10) {
            levelRow
            Button {
                if test.isRunning { test.stop(); return }
                if dictation.isListening || dictation.phase == .working {
                    refusal = "Finish dictating first."
                    return
                }
                refusal = nil
                test.start()
            } label: {
                Label(test.isRunning ? "Stop" : "Sound check, 2 seconds",
                      systemImage: test.isRunning ? "stop.fill" : "waveform")
            }
            .buttonStyle(MainButtonStyle(colour: .green))
            .fixedSize()
            .accessibilityIdentifier("micTest.button")
            }
        }
        .padding(10)
        .background(MicCard.colour.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("micCard")
        .onDisappear { test.stop() }
        #if os(macOS)
        // 0.19.2: Sound check picked in the microphone pill's list runs by itself once this card shows.
        .onAppear { if MicTest.startWhenShown { MicTest.startWhenShown = false; test.start() } }
        .onReceive(NotificationCenter.default.publisher(for: .micCheckRun)) { _ in
            if MicTest.startWhenShown { MicTest.startWhenShown = false; test.start() }
        }
        #endif
        // A dictation started by the key or the keyboard ends a running check, so the two never share the microphone.
        .onChange(of: dictation.phase) { _, now in
            if now != .idle, test.isRunning { test.stop() }
        }
    }

    /// The bar moves with your voice while recording; after the check it says what it heard.
    @ViewBuilder
    private var levelRow: some View {
        HStack(spacing: 8) {
            switch test.phase {
            case .recording:
                Image(systemName: "mic.fill").foregroundStyle(.red)
                LevelBar(level: test.level)
                Text("Speak now").foregroundStyle(.secondary)
            case .playing:
                Image(systemName: "speaker.wave.2.fill").foregroundStyle(.blue)
                Text("Playing it back to you…").foregroundStyle(.secondary)
            case .done(let verdict):
                Image(systemName: MicCard.symbol(verdict)).foregroundStyle(MicCard.tint(verdict))
                Text(verdict.words)
            case .failed(let why):
                Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                Text(why)
            case .idle:
                Image(systemName: "mic").foregroundStyle(.secondary)
                Text(refusal ?? "Records 2 s, plays it back, says what it heard.")
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .font(.subheadline)
        .frame(minHeight: 22)
        .accessibilityIdentifier("micTest.result")
    }

    static func symbol(_ verdict: MicPick.Verdict) -> String {
        switch verdict {
        case .clear: return "checkmark.circle.fill"
        case .quiet: return "exclamationmark.circle.fill"
        case .silent: return "xmark.circle.fill"
        }
    }

    static func tint(_ verdict: MicPick.Verdict) -> Color {
        switch verdict {
        case .clear: return .green
        case .quiet: return .orange
        case .silent: return .red
        }
    }

    #if os(iOS)
    static var phoneInputName: String {
        let session = AVAudioSession.sharedInstance()
        return session.currentRoute.inputs.first?.portName
            ?? session.availableInputs?.first?.portName
            ?? "this device's microphone"
    }
    #endif
}

private struct LevelBar: View {
    let level: Float
    var body: some View {
        GeometryReader { box in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule().fill(MicCard.colour).frame(width: max(6, box.size.width * CGFloat(level)))
            }
        }
        .frame(height: 6)
        .animation(.linear(duration: 0.1), value: level)
    }
}

#if os(macOS)
/// 0.17: every microphone on the Mac, with a tick on the one Dictation listens with. Tap a row to choose it.
struct MicList: View {
    /// The AirPods note: shown in Settings; left out on the Dictate page so it fits one screen (0.17.1).
    var withNote = true
    @AppStorage("microphone") private var choice = MicChoice.builtIn.rawValue
    @AppStorage(MicChoice.chosenKey) private var chosenID = ""
    @State private var mics: [Row] = []
    @State private var systemName = ""

    /// One microphone row; `-sample` shows invented names (guide pictures, public code).
    struct Row: Identifiable { let id: String; let name: String; let builtIn: Bool; let symbol: String }

    var body: some View {
        let using = Launch.sample ? "own" : Recorder.device(for: MicChoice(rawValue: choice) ?? .builtIn)?.uniqueID
        VStack(alignment: .leading, spacing: 0) {
            row(title: "As in the Mac's Sound settings", detail: systemName,
                symbol: "gearshape", ticked: choice == MicChoice.system.rawValue, id: "system") {
                choice = MicChoice.system.rawValue
            }
            ForEach(mics) { mic in
                row(title: mic.name, detail: mic.builtIn ? "the Mac's own" : "",
                    symbol: mic.symbol,
                    ticked: choice != MicChoice.system.rawValue && using == mic.id, id: mic.id) {
                    if mic.builtIn {
                        choice = MicChoice.builtIn.rawValue
                    } else {
                        chosenID = mic.id
                        choice = MicChoice.device.rawValue
                    }
                }
            }
            if withNote {
                Text("AirPods need about 3 s to switch on and lose the first words; the Mac's own and USB microphones start at once.")
                .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .onAppear(perform: reload)
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureDevice.wasConnectedNotification)) { _ in reload() }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureDevice.wasDisconnectedNotification)) { _ in reload() }
        .accessibilityIdentifier("micList")
    }

    private func reload() {
        if Launch.sample {
            mics = [Row(id: "own", name: "MacBook Pro Microphone", builtIn: true, symbol: "laptopcomputer"),
                    Row(id: "usb", name: "Studio Mic USB", builtIn: false, symbol: "mic"),
                    Row(id: "pods", name: "AirPods Pro", builtIn: false, symbol: "headphones")]
            systemName = "AirPods Pro"
            return
        }
        mics = Recorder.microphones().map {
            Row(id: $0.uniqueID, name: $0.localizedName, builtIn: Recorder.isBuiltIn($0), symbol: Self.symbol($0))
        }
        systemName = AVCaptureDevice.default(for: .audio)?.localizedName ?? ""
    }

    private static func symbol(_ mic: AVCaptureDevice) -> String { Recorder.symbol(mic) }

    private func row(title: String, detail: String, symbol: String, ticked: Bool, id: String,
                     pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark").fontWeight(.semibold)
                    .foregroundStyle(MicCard.colour).opacity(ticked ? 1 : 0)
                    .frame(width: 16)
                Image(systemName: symbol).foregroundStyle(ticked ? MicCard.colour : .secondary).frame(width: 20)
                Text(title).fontWeight(ticked ? .semibold : .regular)
                if !detail.isEmpty { Text("· " + detail).foregroundStyle(.secondary).lineLimit(1) }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(ticked ? .isSelected : [])
        .accessibilityIdentifier("mic." + id)
    }
}
#endif

#if os(macOS)
/// 0.17.1, his ask: the input volume of the microphone Dictation uses (the Mac's own setting, as in Mic Check).
enum MicVolume {
    static func deviceID(uid: String) -> AudioDeviceID? {
        var id = AudioDeviceID(0)
        var cfUID = uid as CFString
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        let status = withUnsafeMutablePointer(to: &cfUID) { uidPointer in
            AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address,
                                       UInt32(MemoryLayout<CFString>.size), uidPointer, &size, &id)
        }
        return status == noErr && id != 0 ? id : nil
    }

    /// The elements that carry a volume: the main one, else each of the first two channels.
    private static func elements(_ device: AudioDeviceID) -> [UInt32] {
        for list in [[kAudioObjectPropertyElementMain], [1, 2]] {
            let found = list.filter { element in
                var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar,
                                                         mScope: kAudioDevicePropertyScopeInput, mElement: element)
                var settable: DarwinBoolean = false
                return AudioObjectHasProperty(device, &address)
                    && AudioObjectIsPropertySettable(device, &address, &settable) == noErr && settable.boolValue
            }
            if !found.isEmpty { return found }
        }
        return []
    }

    /// 0…1, or nil when this microphone has no volume the Mac lets us change.
    static func get(_ device: AudioDeviceID) -> Float? {
        guard let element = elements(device).first else { return nil }
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar,
                                                 mScope: kAudioDevicePropertyScopeInput, mElement: element)
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    static func set(_ device: AudioDeviceID, _ value: Float) {
        var level = Float32(max(0, min(1, value)))
        for element in elements(device) {
            var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar,
                                                     mScope: kAudioDevicePropertyScopeInput, mElement: element)
            AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &level)
        }
    }
}

struct MicVolumeRow: View {
    @AppStorage("microphone") private var choice = MicChoice.builtIn.rawValue
    @AppStorage(MicChoice.chosenKey) private var chosenID = ""
    @State private var device: AudioDeviceID?
    @State private var volume: Float = 0.6
    @State private var settable = true

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "mic").foregroundStyle(MicCard.colour).frame(width: 20)
            if settable {
                Slider(value: Binding(get: { volume }, set: { volume = $0; if let device { MicVolume.set(device, $0) } }),
                       in: 0...1)
                    .tint(MicCard.colour)
                    .accessibilityIdentifier("micVolume")
                Text("\(Int((volume * 100).rounded())) %").monospacedDigit().frame(width: 44, alignment: .trailing)
            } else {
                Text("This microphone sets its own volume.").font(.subheadline).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        }
        .onAppear(perform: reload)
        .onChange(of: choice) { _, _ in reload() }
        .onChange(of: chosenID) { _, _ in reload() }
    }

    private func reload() {
        if Launch.sample { volume = 0.6; settable = true; device = nil; return }
        guard let uid = Recorder.device(for: MicChoice(rawValue: choice) ?? .builtIn)?.uniqueID,
              let id = MicVolume.deviceID(uid: uid), let value = MicVolume.get(id) else {
            device = nil; settable = false; return
        }
        device = id; volume = value; settable = true
    }
}
#endif
