import Foundation
import SwiftUI
import AVFoundation
#if os(macOS)
import CoreAudio
#endif
import FoundationModels
import DictationCore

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

/// 0.16.2: how loud it is while listening, on its own, so only the views that draw it follow it.
@MainActor
final class LevelMeter: ObservableObject {
    @Published var level: Float = 0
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
    /// How loud, 0…1, while listening. 0.16.2: kept in its own small object (`meter`), because it changes 20 times
    /// a second — as a @Published value here it redrew the menu-bar icon and every screen 20 times a second, which
    /// flooded Control Center and the window server and could freeze the whole Mac.
    let meter = LevelMeter()
    var level: Float { meter.level }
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
    /// Per language: does it listen with the listener that learns My words (0.2)?
    @Published private(set) var learnsWords: [Language: Bool] = [:]
    #if os(macOS)
    /// Whisper, the optional stronger listener on the Mac (0.2).
    let whisper: Whisper
    #endif

    let store: Store
    private let recorder = Recorder()
    private var targetApp = ""
    /// 0.5: the language for the live preview under Automatic — the one heard last (English at first).
    var lastHeardLanguage: Language { lastLanguage ?? .en }

    private var lastLanguage: Language? {
        get { UserDefaults.standard.string(forKey: "lastLanguage").flatMap(Language.init(rawValue:)) }
        set { UserDefaults.standard.set(newValue?.rawValue, forKey: "lastLanguage") }
    }

    #if os(macOS)
    init(store: Store, whisper: Whisper) {
        self.store = store
        self.whisper = whisper
        language = Dictation.savedLanguage
        setUp()
    }
    #else
    init(store: Store) {
        self.store = store
        language = Dictation.savedLanguage
        setUp()
    }
    #endif

    private static var savedLanguage: LanguageChoice {
        UserDefaults.standard.string(forKey: "language").flatMap(LanguageChoice.init(rawValue:)) ?? .auto
    }

    private func setUp() {
        recorder.onLevel = { [weak self] level in
            guard let self, self.phase == .listening else { return }
            // Rise quickly, fall slowly: calmer bars.
            let old = self.meter.level
            self.meter.level = level > old ? level : old * 0.8 + level * 0.2
        }
        if Launch.sample { latest = store.library.liveTexts.first }
    }

    var isListening: Bool { phase == .listening }

    // MARK: Languages on this device

    func checkLanguages() async {
        guard !Launch.sample else {
            readiness = [.en: .ready, .sv: .ready, .de: .needsDownload]
            learnsWords = [.en: true, .sv: true, .de: true]
            return
        }
        for language in Language.allCases where readiness[language] != .downloading {
            readiness[language] = await Listener.readiness(language)
            learnsWords[language] = await Listener.learnsWords(language)
        }
        // Each app must ask Apple for its languages once, even when the Mac or iPhone already has them.
        // The app asks by itself at its first start, one language after the other; the button stays as a second way.
        guard !askedForPacks else { return }
        askedForPacks = true
        for language in Language.allCases where readiness[language] == .needsDownload {
            await fetch(language)
        }
        // 0.2: English and German move to the dictation listener, which learns My words. Its pack is fetched
        // quietly; until it is there, the language keeps listening as before.
        for language in Language.allCases where learnsWords[language] == false {
            await Listener.installDictationPack(language)
            learnsWords[language] = await Listener.learnsWords(language)
            readiness[language] = await Listener.readiness(language)
        }
    }

    private var askedForPacks = false

    func fetch(_ language: Language) async {
        readiness[language] = .downloading
        try? await Listener.install(language)
        readiness[language] = await Listener.readiness(language)
        learnsWords[language] = await Listener.learnsWords(language)
    }

    // MARK: One dictation

    static func microphoneAllowed() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio)
        default: return false
        }
    }

    /// 0.20: when this listening began (for the "Writing…" time limit).
    private(set) var listenStartedAt = Date()
    private var listenSession = 0

    /// 0.20.1: for the page's own button — stops by itself after `StuckLimit.listening` seconds and hands the text to
    /// `stopsBySelf` (the hold key on the Mac has its own timer in MacController).
    @discardableResult
    func start(style: Style, app: String = "", stopsBySelf: @escaping (TextEntry?) -> Void) async -> Bool {
        let started = await start(style: style, app: app)
        guard started else { return false }
        let session = listenSession
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(StuckLimit.listening * 1_000_000_000))
            guard let self, self.phase == .listening, self.listenSession == session else { return }
            stopsBySelf(await self.finishWithinLimit())
        }
        return true
    }

    /// 0.20.1: `finish`, but "Writing…" may take at most 15 s plus a quarter of the recording; then it gives up
    /// with "Took too long — please try again" (the page has no live words to fall back on).
    func finishWithinLimit(liveText: String = "") async -> TextEntry? {
        let limit = StuckLimit.writing(seconds: Date().timeIntervalSince(listenStartedAt))
        let entry = await withTimeLimit(limit) { [weak self] in await self?.finish(liveText: liveText) }
        if entry == nil, phase == .working {
            abandonFinish()
            phase = .failed("Took too long — please try again")
        }
        return entry
    }

    /// Starts listening. `app` is the app the text will go to ("" for the page inside the app).
    @discardableResult
    func start(style: Style, app: String = "") async -> Bool {
        guard phase != .listening, phase != .working else { return false }
        self.style = style
        targetApp = app
        locked = false
        guard !Launch.sample else { phase = .listening; meter.level = 0.5; return true }
        guard await Dictation.microphoneAllowed() else {
            phase = .failed("The microphone is not allowed. Turn it on in Settings.")
            return false
        }
        do {
            try recorder.start()
            if style.usesWritingHelp { Tidier.warmUp() }
            meter.level = 0
            listenStartedAt = Date()
            listenSession += 1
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
        meter.level = 0
        phase = .idle
    }

    /// 0.20: counts the finishes, so one the Mac stopped waiting for cannot change anything later.
    private var finishRound = 0

    /// 0.20 never stuck: "Writing…" took too long. The running finish is dropped (its answer is ignored).
    func abandonFinish() {
        guard phase == .working else { return }
        finishRound += 1
        phase = .idle
    }

    /// 0.20: keeps the live words the pill showed as the text (tidied by the rules only), when the full listening took too long.
    func keepLive(_ liveText: String) -> TextEntry? {
        let raw = liveText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        let words = store.library.liveWords
        let spoken = language.candidates.count == 1 ? language.candidates[0] : lastHeardLanguage
        var text = Rules.tidy(raw, language: spoken, words: words, removeFillers: style != .asSpoken)
        text = Rules.expand(text, phrases: store.library.livePhrases)
        guard !text.isEmpty else { return nil }
        let entry = TextEntry(text: text, raw: raw, language: spoken, style: style, app: targetApp, device: Store.deviceName)
        store.add(entry)
        latest = entry
        return entry
    }

    func clearFailure() {
        if case .failed = phase { phase = .idle }
    }

    /// Stops, turns the sound into tidy text and keeps it. Returns nil when nothing was said.
    func finish(liveText: String = "") async -> TextEntry? {
        let liveText = liveText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard phase == .listening else { return nil }
        phase = .working   // first, so a second key press cannot finish the same recording twice
        finishRound += 1
        let round = finishRound
        // 0.20: once the Mac gave up waiting (`abandonFinish`), a late answer changes nothing.
        func settle(_ new: Phase) { if round == finishRound { phase = new } }
        locked = false
        meter.level = 0
        let url = await recorder.stop()
        defer { Recorder.remove(url) }
        guard !Launch.sample else { settle(.idle); return store.library.liveTexts.first }
        guard let url else { settle(.idle); return nil }
        // Not a single loud moment: the microphone is muted, turned off, or not the one you speak into.
        guard recorder.peak >= Recorder.silentBelow || !liveText.isEmpty else {
            Recorder.remove(url)
            settle(.failed("No sound — is the microphone muted?"))
            return nil
        }

        let words = store.library.liveWords
        let hints = words.map(\.text)
        let length = Listener.seconds(of: url)
        let tooShort = length < Listener.shortest && liveText.isEmpty
        guard !tooShort else { settle(.idle); return nil }

        // 1a. Mac with Whisper on: Whisper listens first. Too slow, failed or nothing heard → Apple's listening.
        var whispered: LanguagePick.Candidate?
        #if os(macOS)
        if whisper.isReady {
            let engine = whisper.engine
            let languages = language.candidates
            if let heard = await withTimeLimit(liveText.isEmpty ? Whisper.timeLimit(seconds: length) : min(3, Whisper.timeLimit(seconds: length)), {
                try? await engine.hear(file: url, languages: languages, words: hints)
            }) {
                whispered = LanguagePick.Candidate(language: heard.language, text: heard.text, confidence: heard.confidence)
            }
        }
        #endif

        // 1b. Apple's listening: once per language that is asked for and ready, at the same time.
        let ready = language.candidates.filter { readiness[$0] == .ready || readiness[$0] == nil }
        var heard: [Heard] = []
        if whispered == nil && length >= Listener.shortest {
            // Each listener gets 10 seconds plus the length of the recording; after that the app goes on without it.
            // 0.15.3: when the pill already showed words, a slow second listening is not waited for: 2.5 s + a third of the length.
            let limit = liveText.isEmpty ? 10 + length : 2.5 + length / 3
            await withTaskGroup(of: Heard?.self) { group in
                for candidate in ready {
                    group.addTask {
                        await withTimeLimit(limit) { try? await Listener.hear(file: url, language: candidate, words: hints) }
                    }
                }
                for await result in group { if let result { heard.append(result) } }
            }
        }
        guard round == finishRound else { return nil }   // 0.20: given up on while listening
        let candidates = heard.map { LanguagePick.Candidate(language: $0.language, text: $0.text, confidence: $0.confidence) }
        // 0.15.2: when the file listener gives nothing (or is not sure), the live words you saw in the pill are used.
        let live = liveText.isEmpty ? nil
            : LanguagePick.Candidate(language: language.candidates.count == 1 ? language.candidates[0] : lastHeardLanguage,
                                     text: liveText, confidence: 0.5)
        guard let best = whispered ?? LanguagePick.pick(candidates, last: lastLanguage) ?? live else {
            if ready.isEmpty {
                settle(.failed("No language is ready on this device yet. See Settings."))
            } else if heard.contains(where: { !$0.text.isEmpty }) {
                settle(.failed("I could not make that out. Is the language ready on this device? See Settings."))
            } else {
                settle(.idle)
            }
            return nil
        }
        lastLanguage = best.language

        // 2. Tidy by rule, 3. tidy with the writing help (when the style asks for it), 4. short phrases last.
        let phrases = store.library.livePhrases
        let usedStyle = style
        store.countFixes(Rules.fixes(in: best.text, words: words))
        var text = Rules.tidy(best.text, language: best.language, words: words, removeFillers: usedStyle != .asSpoken)
        // Tidied is done by the rules alone: Apple's writing help took 4–10 seconds on his Mac (1 Dec 2026),
        // and the listening already sets commas and full stops. Only Short, Polite and Notes use it (0.1.5).
        if usedStyle.usesWritingHelp, !Rules.isOnlyPhrase(text, phrases: phrases),
           let instructions = Styles.instructions(style: usedStyle, language: best.language, words: words),
           let rewritten = await Tidier.rewrite(text, instructions: instructions),
           round == finishRound,
           Styles.accepts(original: text, rewritten: rewritten, style: usedStyle) {
            text = Rules.neat(Rules.spell(rewritten, words: words))
        }
        text = Rules.expand(text, phrases: phrases)
        guard !text.isEmpty else { settle(.idle); return nil }

        let entry = TextEntry(text: text, raw: best.text, language: best.language, style: usedStyle,
                              app: targetApp, device: Store.deviceName)
        guard round == finishRound else { return nil }
        store.add(entry)
        latest = entry
        phase = .idle
        return entry
    }
}
