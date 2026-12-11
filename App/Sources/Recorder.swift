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
    /// Whatever the Mac's Sound settings use (for example AirPods, which need about 3 seconds to switch on).
    case system
    /// 0.17: one microphone picked by hand on the Dictate page or in Settings (its id in `chosenKey`).
    case device
    var id: String { rawValue }
    static let chosenKey = "microphoneDevice"
    var name: String {
        switch self {
        case .builtIn: return "The Mac's own microphone"
        case .system: return "As in the Mac's Sound settings"
        case .device: return "A microphone picked by hand"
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
    /// 0.5: the live sound, for the words shown in the pill while you speak (set by `LiveWords`).
    nonisolated(unsafe) static var soundTap: ((AVAudioPCMBuffer) -> Void)?
    private let soundQueue = DispatchQueue(label: "dictation.sound")
    private var session: AVCaptureSession?
    private var output: AVCaptureAudioFileOutput?
    private var finished: CheckedContinuation<Void, Never>?
    private let lock = NSLock()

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
        let output = AVCaptureAudioFileOutput()
        output.audioSettings = Recorder.settings
        guard session.canAddInput(input), session.canAddOutput(output) else { throw RecordError.noMicrophone }
        session.addInput(input)
        session.addOutput(output)
        let data = AVCaptureAudioDataOutput()
        if session.canAddOutput(data) {
            data.setSampleBufferDelegate(self, queue: soundQueue)
            session.addOutput(data)
        }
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

#if os(macOS)
extension Recorder: AVCaptureAudioDataOutputSampleBufferDelegate {
    /// 0.5: hands the live sound to the preview listener; the file recording is not touched.
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let tap = Recorder.soundTap,
              let description = CMSampleBufferGetFormatDescription(sampleBuffer) else { return }
        let format = AVAudioFormat(cmAudioFormatDescription: description)
        let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sampleBuffer))
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        buffer.frameLength = frames
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sampleBuffer, at: 0, frameCount: Int32(frames),
                                                           into: buffer.mutableAudioBufferList) == noErr else { return }
        tap(buffer)
    }
}
#endif
