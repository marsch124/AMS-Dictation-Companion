#if os(macOS)
import Foundation
import WhisperKit
#if canImport(DictationCore)
import DictationCore
#endif

/// Whisper on the Mac (WhisperKit by argmax, MIT): an optional, stronger listener (0.2).
///
/// The model (about 1.6 GB) is fetched once from Hugging Face into Application Support/Whisper, the only thing
/// this app ever downloads. After that it works without the internet. Apple's listener stays the fallback:
/// when Whisper is not ready, fails or is too slow, the dictation goes through Apple's listening instead.
/// iPhone and iPad never use it.
actor WhisperEngine {

    /// large-v3 "turbo": WhisperKit's pick "on macOS for maximum speed and accuracy".
    static let variant = "openai_whisper-large-v3-v20240930_turbo"
    static let repo = "argmaxinc/whisperkit-coreml"
    /// About this much is downloaded once (the files of the variant above add up to 1,638 MB).
    static let downloadSize = "about 1.6 GB"

    let base: URL
    private var kit: WhisperKit?

    init(base: URL = WhisperEngine.defaultBase) { self.base = base }

    static var defaultBase: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Whisper", isDirectory: true)
    }

    nonisolated var modelFolder: URL {
        base.appendingPathComponent("models/\(Self.repo)/\(Self.variant)", isDirectory: true)
    }

    /// Written once the model was downloaded AND loaded once (the tokenizer is fetched during that first load).
    nonisolated var readyMark: URL { base.appendingPathComponent("ready.txt") }

    nonisolated var isDownloaded: Bool { FileManager.default.fileExists(atPath: readyMark.path) }

    var isLoaded: Bool { kit != nil }

    /// Fetches the model. `progress` gets 0…1. Cancel by cancelling the task that calls this.
    func download(progress: @escaping @Sendable (Double) -> Void) async throws {
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        _ = try await WhisperKit.download(variant: Self.variant, downloadBase: base, from: Self.repo,
                                          progressCallback: { progress($0.fractionCompleted) })
        try Task.checkCancellation()
    }

    /// Loads the model into memory. The very first time the Mac prepares it for its chips, which takes a while.
    func load() async throws {
        if kit != nil { return }
        let config = WhisperKitConfig(model: nil, downloadBase: base, modelFolder: modelFolder.path, tokenizerFolder: base,
                                      verbose: false, logLevel: .error, prewarm: true, load: true, download: false)
        let kit = try await WhisperKit(config)
        self.kit = kit
        try? Data("ready\n".utf8).write(to: readyMark)
    }

    func unload() async {
        await kit?.unloadModels()
        kit = nil
    }

    /// Removes the model from the Mac.
    func remove() async {
        await unload()
        try? FileManager.default.removeItem(at: base)
    }

    /// Hears the file. `languages` are the ones asked for (one, or all three for Automatic); Whisper picks
    /// among only these. `words` are My words, handed to Whisper as the text "before", so it spells them right.
    /// Returns nil when Whisper is not loaded or heard no speech.
    func hear(file: URL, languages: [Language], words: [String]) async throws -> Heard? {
        guard let kit, let first = languages.first else { return nil }
        var prompt: [Int]?
        if !words.isEmpty, let tokenizer = kit.tokenizer {
            prompt = tokenizer.encode(text: " " + words.joined(separator: ", "))
                .filter { $0 < tokenizer.specialTokens.specialTokenBegin }
        }
        // One language: fixed. Automatic: Whisper finds the language in the same pass (measured 1 Dec 2026: a
        // separate detection first cost another half second). WhisperKit only tells the language it picked, so a
        // pick outside the three is mapped to the nearest one and heard once more with that language fixed.
        var language: Language? = languages.count == 1 ? first : nil
        var results = try await kit.transcribe(audioPath: file.path, decodeOptions: Self.options(language, prompt: prompt))
        if language == nil {
            let picked = Self.nearest(results.first?.language, among: languages)
            language = picked
            if results.first?.language != picked.rawValue {
                try Task.checkCancellation()
                results = try await kit.transcribe(audioPath: file.path, decodeOptions: Self.options(picked, prompt: prompt))
            }
        }
        let segments = results.flatMap(\.segments)
        // Whisper writes something even for noise ("Thank you."): a segment it thinks holds no speech is dropped.
        let spoken = segments.filter { $0.noSpeechProb < 0.6 }
        let text = Whisper.clean(spoken.map(\.text).joined(separator: " "))
        guard !text.isEmpty else { return nil }
        let logProb = spoken.map { Double($0.avgLogprob) }.reduce(0, +) / Double(max(1, spoken.count))
        return Heard(language: language ?? first, text: text, confidence: exp(logProb))
    }

    private static func options(_ language: Language?, prompt: [Int]?) -> DecodingOptions {
        var options = DecodingOptions(verbose: false, task: .transcribe, language: language?.rawValue, temperature: 0,
                                      temperatureFallbackCount: 2, usePrefillPrompt: true, detectLanguage: language == nil,
                                      skipSpecialTokens: true, withoutTimestamps: true)
        options.promptTokens = prompt
        return options
    }

    /// The language Whisper picked, or the nearest of the ones asked for: Norwegian, Danish and the like
    /// count as Swedish, Dutch and the like as German, anything else as the first one asked for.
    static func nearest(_ code: String?, among languages: [Language]) -> Language {
        let first = languages.first ?? .en
        guard let code else { return first }
        if let exact = Language(rawValue: code), languages.contains(exact) { return exact }
        let near: [String: Language] = ["no": .sv, "nn": .sv, "da": .sv, "is": .sv, "fo": .sv,
                                        "nl": .de, "af": .de, "lb": .de, "yi": .de]
        if let close = near[code], languages.contains(close) { return close }
        return languages.contains(.en) ? .en : first
    }
}

/// What the screens show about Whisper, and the one place that runs it.
@MainActor
final class Whisper: ObservableObject {

    enum State: Equatable {
        /// Not on this Mac.
        case notDownloaded
        case downloading(Double)
        /// On this Mac but switched off (not in memory).
        case downloaded
        /// Loading; the first time the Mac prepares the model for its chips.
        case preparing
        case ready
        case failed(String)
    }

    @Published private(set) var state: State
    /// The switch in Settings. Off means Apple's listening only.
    @Published private(set) var isOn: Bool

    let engine = WhisperEngine()
    private var work: Task<Void, Never>?

    init() {
        isOn = UserDefaults.standard.bool(forKey: "useWhisper")
        state = engine.isDownloaded ? .downloaded : .notDownloaded
        // Pictures and screen tests: `-whisper:ready|downloading|off` shows that state with nothing real behind it.
        if Launch.sample {
            switch Launch.value("whisper") {
            case "downloading": isOn = true; state = .downloading(0.42)
            case "off": isOn = false; state = .notDownloaded
            default: isOn = true; state = .ready
            }
        }
    }

    func setOn(_ on: Bool) {
        isOn = on
        UserDefaults.standard.set(on, forKey: "useWhisper")
        if on {
            start()
        } else {
            work?.cancel()
            work = nil
            Task { await engine.unload() }
            state = engine.isDownloaded ? .downloaded : .notDownloaded
        }
    }

    /// Downloads when needed, then loads. Called when the switch goes on and at the app's start.
    func start() {
        guard isOn, !Launch.sample, work == nil, state != .ready else { return }
        let engine = self.engine
        work = Task { [weak self] in
            do {
                if !engine.isDownloaded {
                    self?.state = .downloading(0)
                    try await engine.download { fraction in
                        Task { @MainActor [weak self] in
                            if case .downloading = self?.state { self?.state = .downloading(fraction) }
                        }
                    }
                }
                try Task.checkCancellation()
                self?.state = .preparing
                try await engine.load()
                try Task.checkCancellation()
                self?.state = .ready
            } catch {
                if !Task.isCancelled {
                    self?.state = .failed(engine.isDownloaded ? "Could not start Whisper" : "Could not download")
                }
            }
            self?.work = nil
        }
    }

    /// Stops a download that is running and removes what was fetched so far.
    func cancel() { remove() }

    /// Takes the model off the Mac and turns Whisper off.
    func remove() {
        work?.cancel()
        work = nil
        isOn = false
        UserDefaults.standard.set(false, forKey: "useWhisper")
        state = .notDownloaded
        let engine = self.engine
        Task { await engine.remove() }
    }

    /// Is Whisper on and ready for the next dictation?
    var isReady: Bool { isOn && state == .ready }

    /// How long Whisper may take before Apple's listening is asked instead: 4 seconds plus a third of the
    /// recording's length (measured on the owner's M1 Max: see the 0.2 notes in the spec).
    nonisolated static func timeLimit(seconds length: Double) -> Double { 4 + length / 3 }

    /// Whisper's text without doubled spaces or the "..." it sometimes ends with.
    nonisolated static func clean(_ text: String) -> String {
        var text = text
        while text.contains("  ") { text = text.replacingOccurrences(of: "  ", with: " ") }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
#endif
