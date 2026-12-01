import Foundation
import SwiftUI
import AVFoundation
#if os(macOS)
import CoreAudio
#endif
import FoundationModels
import DictationCore

/// Which microphone the Mac listens with.
enum MicChoice: String, CaseIterable, Identifiable {
    /// The Mac's own microphone: starts at once.
    case builtIn
    /// Whatever the Mac's Sound settings use (for example AirPods, which need about 3 seconds to switch on).
    case system
    var id: String { rawValue }
    var name: String {
        switch self {
        case .builtIn: return "The Mac's own microphone"
        case .system: return "As in the Mac's Sound settings"
        }
    }
    static var current: MicChoice {
        UserDefaults.standard.string(forKey: "microphone").flatMap(MicChoice.init(rawValue:)) ?? .builtIn
    }
}

/// Records the voice into a short sound file and tells how loud it is. The file is removed as soon as it is text.
///
/// Mac: AVCaptureSession with a chosen microphone, written by AVCaptureAudioFileOutput (0.1.5). The Mac's own
/// microphone is the default, because a Bluetooth headset first switches into its call mode (measured on his Mac:
/// about 3.4 seconds), and the first words were lost. iPhone and iPad: AVAudioRecorder.
/// 🚨 Never an AVAudioEngine input tap: with a 24 kHz headset it raised an exception Swift cannot catch (0.1.1 crash).
final class Recorder: NSObject {
    /// Called on the main thread with 0…1.
    var onLevel: ((Float) -> Void)?
    /// The loudest moment of the last recording, in decibels (-160 = nothing at all).
    private(set) var peak: Float = -160
    /// A recording that never got louder than this had no sound: the microphone is muted or not working.
    static let silentBelow: Float = -70

    private var meter: Timer?
    private var url: URL?

    enum RecordError: LocalizedError {
        case noMicrophone
        var errorDescription: String? { "No microphone was found." }
    }

    /// What the listening wants: 16,000 Hz, one channel, 16-bit. The recorder converts from whatever the microphone gives.
    private static let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: 16_000.0,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
    ]

    #if os(macOS)
    private var session: AVCaptureSession?
    private var output: AVCaptureAudioFileOutput?
    private var finished: CheckedContinuation<Void, Never>?
    private let lock = NSLock()

    /// The microphone for this choice; the Mac's own one when it cannot be found.
    static func device(for choice: MicChoice = .current) -> AVCaptureDevice? {
        let builtIn = AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone], mediaType: .audio, position: .unspecified)
            .devices.first { $0.transportType == Int32(bitPattern: kAudioDeviceTransportTypeBuiltIn) }
        switch choice {
        case .builtIn: return builtIn ?? AVCaptureDevice.default(for: .audio)
        case .system: return AVCaptureDevice.default(for: .audio) ?? builtIn
        }
    }
    #else
    private var recorder: AVAudioRecorder?
    #endif

    private static func newURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("dictation-" + UUID().uuidString + ".caf")
    }

    /// Call on the main thread.
    func start() throws {
        peak = -160
        let url = Recorder.newURL()
        #if os(macOS)
        guard let device = Recorder.device() else { throw RecordError.noMicrophone }
        let session = AVCaptureSession()
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureAudioFileOutput()
        output.audioSettings = Recorder.settings
        guard session.canAddInput(input), session.canAddOutput(output) else { throw RecordError.noMicrophone }
        session.addInput(input)
        session.addOutput(output)
        session.startRunning()
        output.startRecording(to: url, outputFileType: .caf, recordingDelegate: self)
        self.session = session
        self.output = output
        #else
        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.record, mode: .default)
        try audio.setActive(true)
        let recorder = try AVAudioRecorder(url: url, settings: Recorder.settings)
        recorder.isMeteringEnabled = true
        guard recorder.prepareToRecord(), recorder.record() else {
            Recorder.remove(url)
            throw RecordError.noMicrophone
        }
        self.recorder = recorder
        #endif
        self.url = url
        let meter = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self, let decibel = self.currentLevel() else { return }   // -160 (nothing) … 0 (full)
            self.peak = max(self.peak, decibel)
            self.onLevel?(max(0, min(1, (decibel + 50) / 45)))
        }
        RunLoop.main.add(meter, forMode: .common)
        self.meter = meter
    }

    private func currentLevel() -> Float? {
        #if os(macOS)
        return output?.connections.first?.audioChannels.first?.averagePowerLevel
        #else
        guard let recorder else { return nil }
        recorder.updateMeters()
        return recorder.averagePower(forChannel: 0)
        #endif
    }

    /// Stops and hands over the finished sound file (nil if nothing was recorded). The file is complete when this returns.
    func stop() async -> URL? {
        meter?.invalidate()
        meter = nil
        let url = self.url
        self.url = nil
        #if os(macOS)
        guard let output = self.output, let session = self.session else { return nil }
        self.output = nil
        self.session = nil
        // The file is only complete once the output says so; reading it earlier gave an empty file (0.1.1).
        let closed: Void? = await withTimeLimit(3) { [weak self] in
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                guard let self else { done.resume(); return }
                self.lock.lock(); self.finished = done; self.lock.unlock()
                output.stopRecording()
            }
            return ()
        }
        if closed == nil { lock.lock(); let waiting = finished; finished = nil; lock.unlock(); waiting?.resume() }
        session.stopRunning()
        #else
        guard let recorder else { return nil }
        recorder.stop()
        self.recorder = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
        return url
    }

    static func remove(_ url: URL?) {
        if let url { try? FileManager.default.removeItem(at: url) }
    }
}

#if os(macOS)
extension Recorder: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection], error: Error?) {
        lock.lock(); let waiting = finished; finished = nil; lock.unlock()
        waiting?.resume()
    }
}
#endif

/// Apple's on-device writing help (Apple Intelligence). Used for tidying beyond the rules; never required.
enum Tidier {
    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    /// Wakes the writing help while you are still speaking, so it answers quickly afterwards.
    static func warmUp() {
        guard isAvailable else { return }
        LanguageModelSession().prewarm()
    }

    /// The rewritten text, or nil when the help is off, too slow (5 seconds) or fails.
    /// Measured on a Mac: about one second for a few sentences once it is awake.
    static func rewrite(_ text: String, instructions: String) async -> String? {
        guard isAvailable else { return nil }
        // Not a task group: a group waits for all its children, also for a writing help that never answers.
        return await withTimeLimit(5) {
            do {
                let session = LanguageModelSession(instructions: instructions)
                let answer = try await session.respond(to: Styles.prompt(for: text), options: GenerationOptions(temperature: 0.1))
                return answer.content
            } catch {
                return nil
            }
        }
    }
}

/// One dictation from start to text: record, listen, tidy, keep.
@MainActor
final class Dictation: ObservableObject {

    enum Phase: Equatable {
        case idle
        case listening
        /// The sound is being turned into text.
        case working
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    /// How loud, 0…1, while listening.
    @Published private(set) var level: Float = 0
    /// Locked on (Mac: the key was tapped twice).
    @Published var locked = false
    /// The style of the dictation that is running or comes next.
    @Published var style: Style = .tidied
    @Published var language: LanguageChoice {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    /// The newest text, for the Dictate page.
    @Published var latest: TextEntry?
    /// Per language: can the device listen in it right now?
    @Published private(set) var readiness: [Language: Listener.Readiness] = [:]

    let store: Store
    private let recorder = Recorder()
    private var targetApp = ""
    private var lastLanguage: Language? {
        get { UserDefaults.standard.string(forKey: "lastLanguage").flatMap(Language.init(rawValue:)) }
        set { UserDefaults.standard.set(newValue?.rawValue, forKey: "lastLanguage") }
    }

    init(store: Store) {
        self.store = store
        language = UserDefaults.standard.string(forKey: "language").flatMap(LanguageChoice.init(rawValue:)) ?? .auto
        recorder.onLevel = { [weak self] level in
            guard let self, self.phase == .listening else { return }
            // Rise quickly, fall slowly: calmer bars.
            self.level = level > self.level ? level : self.level * 0.8 + level * 0.2
        }
        if Launch.sample { latest = store.library.liveTexts.first }
    }

    var isListening: Bool { phase == .listening }

    // MARK: Languages on this device

    func checkLanguages() async {
        guard !Launch.sample else { readiness = [.en: .ready, .sv: .ready, .de: .needsDownload]; return }
        for language in Language.allCases where readiness[language] != .downloading {
            readiness[language] = await Listener.readiness(language)
        }
        // Each app must ask Apple for its languages once, even when the Mac or iPhone already has them.
        // The app asks by itself at its first start, one language after the other; the button stays as a second way.
        guard !askedForPacks else { return }
        askedForPacks = true
        for language in Language.allCases where readiness[language] == .needsDownload {
            await fetch(language)
        }
    }

    private var askedForPacks = false

    func fetch(_ language: Language) async {
        readiness[language] = .downloading
        try? await Listener.install(language)
        readiness[language] = await Listener.readiness(language)
    }

    // MARK: One dictation

    static func microphoneAllowed() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
        default: return false
        }
    }

    /// Starts listening. `app` is the app the text will go to ("" for the page inside the app).
    @discardableResult
    func start(style: Style, app: String = "") async -> Bool {
        guard phase != .listening, phase != .working else { return false }
        self.style = style
        targetApp = app
        locked = false
        guard !Launch.sample else { phase = .listening; level = 0.5; return true }
        guard await Dictation.microphoneAllowed() else {
            phase = .failed("The microphone is not allowed. Turn it on in Settings.")
            return false
        }
        do {
            try recorder.start()
            if style.usesWritingHelp { Tidier.warmUp() }
            level = 0
            phase = .listening
            return true
        } catch {
            phase = .failed("The microphone could not start.")
            return false
        }
    }

    /// Stops and throws the sound away.
    func cancel() {
        guard phase == .listening else { return }
        let recorder = self.recorder
        Task { Recorder.remove(await recorder.stop()) }
        locked = false
        level = 0
        phase = .idle
    }

    func clearFailure() {
        if case .failed = phase { phase = .idle }
    }

    /// Stops, turns the sound into tidy text and keeps it. Returns nil when nothing was said.
    func finish() async -> TextEntry? {
        guard phase == .listening else { return nil }
        phase = .working   // first, so a second key press cannot finish the same recording twice
        locked = false
        level = 0
        let url = await recorder.stop()
        defer { Recorder.remove(url) }
        guard !Launch.sample else { phase = .idle; return store.library.liveTexts.first }
        guard let url else { phase = .idle; return nil }
        // Not a single loud moment: the microphone is muted, turned off, or not the one you speak into.
        guard recorder.peak >= Recorder.silentBelow else {
            Recorder.remove(url)
            phase = .failed("No sound — is the microphone muted?")
            return nil
        }

        // 1. Listen: once per language that is asked for and ready, at the same time.
        let ready = language.candidates.filter { readiness[$0] == .ready || readiness[$0] == nil }
        let words = store.library.liveWords
        let hints = words.map(\.text)
        var heard: [Heard] = []
        let length = Listener.seconds(of: url)
        guard length >= Listener.shortest else { phase = .idle; return nil }
        // Each listener gets 10 seconds plus the length of the recording; after that the app goes on without it.
        let limit = 10 + length
        await withTaskGroup(of: Heard?.self) { group in
            for candidate in ready {
                group.addTask {
                    await withTimeLimit(limit) { try? await Listener.hear(file: url, language: candidate, words: hints) }
                }
            }
            for await result in group { if let result { heard.append(result) } }
        }
        let candidates = heard.map { LanguagePick.Candidate(language: $0.language, text: $0.text, confidence: $0.confidence) }
        guard let best = LanguagePick.pick(candidates, last: lastLanguage) else {
            if ready.isEmpty {
                phase = .failed("No language is ready on this device yet. See Settings.")
            } else if heard.contains(where: { !$0.text.isEmpty }) {
                phase = .failed("I could not make that out. Is the language ready on this device? See Settings.")
            } else {
                phase = .idle
            }
            return nil
        }
        lastLanguage = best.language

        // 2. Tidy by rule, 3. tidy with the writing help (when the style asks for it), 4. short phrases last.
        let phrases = store.library.livePhrases
        let usedStyle = style
        var text = Rules.tidy(best.text, language: best.language, words: words, removeFillers: usedStyle != .asSpoken)
        // Tidied is done by the rules alone: Apple's writing help took 4–10 seconds on his Mac (1 Dec 2026),
        // and the listening already sets commas and full stops. Only Short, Polite and Notes use it (0.1.5).
        if usedStyle.usesWritingHelp, !Rules.isOnlyPhrase(text, phrases: phrases),
           let instructions = Styles.instructions(style: usedStyle, language: best.language, words: words),
           let rewritten = await Tidier.rewrite(text, instructions: instructions),
           Styles.accepts(original: text, rewritten: rewritten, style: usedStyle) {
            text = Rules.neat(Rules.spell(rewritten, words: words))
        }
        text = Rules.expand(text, phrases: phrases)
        guard !text.isEmpty else { phase = .idle; return nil }

        let entry = TextEntry(text: text, raw: best.text, language: best.language, style: usedStyle,
                              app: targetApp, device: Store.deviceName)
        store.add(entry)
        latest = entry
        phase = .idle
        return entry
    }
}
