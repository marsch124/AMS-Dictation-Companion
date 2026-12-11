import Foundation
import AVFoundation
#if os(macOS)
import CoreAudio
#endif
#if canImport(DictationCore)
import DictationCore
#endif

/// Which microphone the Mac listens with.
enum MicChoice: String, CaseIterable, Identifiable {
    /// The Mac's own microphone: starts at once.
    case builtIn
    /// 0.17: one microphone picked by hand on the Dictate page or in Settings (its id in `chosenKey`).
    case device
    var id: String { rawValue }
    static let chosenKey = "microphoneDevice"
    var name: String {
        switch self {
        case .builtIn: return "The Mac's own microphone"
        case .device: return "A microphone picked by hand"
        }
    }
    /// 0.20: a stored "system" (As in the Mac's Sound settings, removed) is no longer a choice and reads as `.builtIn`.
    static var current: MicChoice {
        UserDefaults.standard.string(forKey: "microphone").flatMap(MicChoice.init(rawValue:)) ?? .builtIn
    }
    /// 0.20: rewrites the removed "system" choice to the Mac's own microphone, once, at start.
    static func forgetSoundSettingsChoice() {
        if UserDefaults.standard.string(forKey: "microphone") == "system" {
            UserDefaults.standard.set(MicChoice.builtIn.rawValue, forKey: "microphone")
        }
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
    /// 0.5: the live sound, for the words shown in the pill while you speak (set by `LiveWords`).
    nonisolated(unsafe) static var soundTap: ((AVAudioPCMBuffer) -> Void)?
    private let soundQueue = DispatchQueue(label: "dictation.sound")
    private var session: AVCaptureSession?
    /// 0.19.2: the sound is written by the app itself from the first buffer on. Before, a file output started
    /// recording before the microphone was running and often wrote almost nothing (0.002 s): an empty sound check,
    /// and dictations that only worked thanks to the live words.
    private var data: AVCaptureAudioDataOutput?
    private var writeURL: URL?
    private var writing: AVAudioFile?

    /// 0.17: every microphone the Mac offers, the Mac's own first.
    static func microphones() -> [AVCaptureDevice] {
        var seen = Set<String>()
        return AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified)
            .devices
            .filter { seen.insert($0.uniqueID).inserted }
            .sorted { isBuiltIn($0) && !isBuiltIn($1) }
    }

    /// The sign of a microphone kind: laptop = the Mac's own, headphones = Bluetooth (AirPods), mic = any other.
    static func symbol(_ mic: AVCaptureDevice) -> String {
        if isBuiltIn(mic) { return "laptopcomputer" }
        if mic.transportType == Int32(bitPattern: kAudioDeviceTransportTypeBluetooth) { return "headphones" }
        return "mic"
    }

    static func isBuiltIn(_ device: AVCaptureDevice) -> Bool {
        device.transportType == Int32(bitPattern: kAudioDeviceTransportTypeBuiltIn)
    }

    /// The microphone for this choice (rule: `MicPick.resolve`); the Mac's own one when a picked one is gone.
    static func device(for choice: MicChoice = .current) -> AVCaptureDevice? {
        let all = microphones()
        let mics = all.map { MicPick.Mic(id: $0.uniqueID, name: $0.localizedName, isBuiltIn: isBuiltIn($0)) }
        let id = MicPick.resolve(choice: choice.rawValue,
                                 chosenID: UserDefaults.standard.string(forKey: MicChoice.chosenKey),
                                 mics: mics, systemID: AVCaptureDevice.default(for: .audio)?.uniqueID)
        return all.first { $0.uniqueID == id } ?? AVCaptureDevice.default(for: .audio)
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
        let data = AVCaptureAudioDataOutput()
        guard session.canAddInput(input), session.canAddOutput(data) else { throw RecordError.noMicrophone }
        session.addInput(input)
        soundQueue.sync { writeURL = url; writing = nil }
        data.setSampleBufferDelegate(self, queue: soundQueue)
        session.addOutput(data)
        session.startRunning()
        self.session = session
        self.data = data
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
        return data?.connections.first?.audioChannels.first?.averagePowerLevel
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
        guard let session = self.session else { return nil }
        self.session = nil
        self.data = nil
        session.stopRunning()
        // Closing the file on the sound queue, after its last buffer, makes it complete.
        let wrote: Bool = soundQueue.sync {
            let any = writing != nil
            writing = nil
            writeURL = nil
            return any
        }
        guard wrote else { Recorder.remove(url); return nil }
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
extension Recorder: AVCaptureAudioDataOutputSampleBufferDelegate {
    /// 0.5: hands the live sound to the preview listener; the file recording is not touched.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let description = CMSampleBufferGetFormatDescription(sampleBuffer) else { return }
        let format = AVAudioFormat(cmAudioFormatDescription: description)
        let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sampleBuffer))
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        buffer.frameLength = frames
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sampleBuffer, at: 0, frameCount: Int32(frames),
                                                           into: buffer.mutableAudioBufferList) == noErr else { return }
        // 0.19.2: every buffer goes into the recording (runs on the sound queue, like start/stop's file handling).
        if let url = writeURL {
            if writing == nil {
                writing = try? AVAudioFile(forWriting: url, settings: format.settings, commonFormat: format.commonFormat,
                                           interleaved: format.isInterleaved)
            }
            try? writing?.write(from: buffer)
        }
        Recorder.soundTap?(buffer)
    }
}
#endif
