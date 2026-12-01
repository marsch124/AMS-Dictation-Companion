import Foundation
import Speech
import AVFoundation
#if canImport(DictationCore)
import DictationCore
#endif

/// What one listener heard in one language.
struct Heard: Sendable, Equatable {
    var language: Language
    var text: String
    /// How sure the listener was, 0…1 (the average over the words). A listener set to the wrong
    /// language is much less sure, which is how "Automatic" tells the languages apart.
    var confidence: Double
}

/// Apple's own listening, on the device. Since 0.2 all three languages use Apple's dictation listener
/// (DictationTranscriber), because it is the one that learns My words: handed over as hints, they come out
/// spelled right (measured 1 Dec 2026 on the owner's Mac: "Brixtorp" and "Annika Quellmar" right in English and
/// Swedish with the hints, wrong without; the newer SpeechTranscriber ignores them). It is also surer in the right
/// language (0.93–0.98) and less sure in a wrong one (at most 0.48), which helps "Automatic".
/// English and German fall back to the newer listener while the dictation pack for that language is not on the
/// device yet; the app fetches it by itself.
/// The sound is read from a short file that the recorder wrote and removes again right after.
enum Listener {

    enum Readiness: Equatable { case ready, needsDownload, downloading, notOnThisDevice }

    enum ListenError: LocalizedError {
        case notOnThisDevice(Language)
        var errorDescription: String? {
            switch self {
            case .notOnThisDevice(let language): return "This device cannot listen in \(language.name) by itself."
            }
        }
    }

    private enum Kind { case speech(SpeechTranscriber), dictation(DictationTranscriber) }

    private static func dictation(_ locale: Locale) -> DictationTranscriber {
        DictationTranscriber(locale: locale, contentHints: [], transcriptionOptions: [.punctuation], reportingOptions: [],
                             attributeOptions: [.transcriptionConfidence])
    }

    private static func speech(_ locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [.transcriptionConfidence])
    }

    /// The right listener for a language, set to a locale the device really has: the dictation listener when its
    /// pack is on the device (or for Swedish, which only it knows), else the newer listener when that one is ready.
    private static func kind(for language: Language) async -> Kind? {
        let wanted = Locale(identifier: language.localeID)
        let dictationLocale = await DictationTranscriber.supportedLocale(equivalentTo: wanted)
        if let dictationLocale {
            let module = dictation(dictationLocale)
            if language == .sv { return .dictation(module) }
            if await AssetInventory.status(forModules: [module]) == .installed { return .dictation(module) }
        }
        if language != .sv, let locale = await SpeechTranscriber.supportedLocale(equivalentTo: wanted) {
            let module = speech(locale)
            if dictationLocale == nil { return .speech(module) }
            if await AssetInventory.status(forModules: [module]) == .installed { return .speech(module) }
        }
        return dictationLocale.map { .dictation(dictation($0)) }
    }

    /// Does this language listen with the dictation listener, the one that learns My words?
    static func learnsWords(_ language: Language) async -> Bool {
        if case .dictation = await kind(for: language) { return true }
        return false
    }

    /// The dictation pack for a language that still listens with the newer listener (English, German), so that
    /// it learns My words too. Nothing happens when it is there already or the device cannot have it.
    static func installDictationPack(_ language: Language) async {
        guard let locale = await DictationTranscriber.supportedLocale(equivalentTo: Locale(identifier: language.localeID)) else { return }
        let module = dictation(locale)
        guard (await AssetInventory.status(forModules: [module])) == .supported,
              let request = try? await AssetInventory.assetInstallationRequest(supporting: [module]) else { return }
        try? await request.downloadAndInstall()
    }

    private static func module(_ kind: Kind) -> any SpeechModule {
        switch kind { case .speech(let m): return m; case .dictation(let m): return m }
    }

    /// Can the device listen in this language right now, or must Apple's language pack be fetched first?
    static func readiness(_ language: Language) async -> Readiness {
        guard let kind = await kind(for: language) else { return .notOnThisDevice }
        switch await AssetInventory.status(forModules: [module(kind)]) {
        case .installed: return .ready
        case .downloading: return .downloading
        case .supported: return .needsDownload
        case .unsupported: return .notOnThisDevice
        @unknown default: return .notOnThisDevice
        }
    }

    /// Fetches Apple's language pack for a language (once per device; Apple keeps it up to date).
    static func install(_ language: Language) async throws {
        guard let kind = await kind(for: language) else { throw ListenError.notOnThisDevice(language) }
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [module(kind)]) {
            try await request.downloadAndInstall()
        }
    }

    /// A recording shorter than this holds no speech.
    static let shortest = 0.3

    private static func seconds(of file: AVAudioFile) -> Double {
        let rate = file.fileFormat.sampleRate
        return rate > 0 ? Double(file.length) / rate : 0
    }

    /// How long the recording is, in seconds (0 when it cannot be read).
    static func seconds(of url: URL) -> Double {
        (try? AVAudioFile(forReading: url)).map(seconds(of:)) ?? 0
    }

    /// Listens to the sound file in one language. `words` are "My words", handed over as hints (the dictation
    /// listener uses them; the newer listener, used only until the dictation pack is there, does not).
    static func hear(file url: URL, language: Language, words: [String] = []) async throws -> Heard {
        guard let kind = await kind(for: language) else { throw ListenError.notOnThisDevice(language) }
        let file = try AVAudioFile(forReading: url)
        // An empty recording never gets an answer from Apple's listener (it waits without end), so it is not asked.
        guard seconds(of: file) >= shortest else { return Heard(language: language, text: "", confidence: 0) }
        let context = AnalysisContext()
        if !words.isEmpty { context.contextualStrings[.general] = words }
        let analyzer = try await SpeechAnalyzer(inputAudioFile: file, modules: [module(kind)], analysisContext: context, finishAfterFile: true)
        _ = analyzer   // it runs by itself until the file ends; the results end with it
        var text = ""
        var sure = 0.0, counted = 0.0
        func take(_ part: AttributedString) {
            text += String(part.characters)
            for run in part.runs {
                if let confidence = run[AttributeScopes.SpeechAttributes.ConfidenceAttribute.self] {
                    let weight = Double(part[run.range].characters.count)
                    sure += confidence * weight
                    counted += weight
                }
            }
        }
        switch kind {
        case .speech(let transcriber):
            for try await result in transcriber.results where result.isFinal { take(result.text) }
        case .dictation(let transcriber):
            for try await result in transcriber.results where result.isFinal { take(result.text) }
        }
        return Heard(language: language, text: text.trimmingCharacters(in: .whitespacesAndNewlines),
                     confidence: counted > 0 ? sure / counted : 0)
    }
}
