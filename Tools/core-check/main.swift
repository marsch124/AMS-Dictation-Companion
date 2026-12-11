// 0.20 core-path check: records 2 seconds with the app's real Recorder (App/Sources/Recorder.swift) and fails
// unless more than 1.5 seconds were kept. It would have caught the 0.19.2 bug (only 0.002 s kept).
// Run by Tools/core-check.sh, which Tools/release.sh runs before every Mac release.
import Foundation
import AVFoundation

let recorder = Recorder()
do { try recorder.start() } catch { print("CORE CHECK FAILED: the microphone could not start (\(error))"); exit(1) }
RunLoop.main.run(until: Date().addingTimeInterval(2))
Task {
    let url = await recorder.stop()
    guard let url, let file = try? AVAudioFile(forReading: url) else {
        print("CORE CHECK FAILED: no recording was kept"); exit(1)
    }
    let seconds = Double(file.length) / file.fileFormat.sampleRate
    Recorder.remove(url)
    if seconds > 1.5 {
        print(String(format: "CORE CHECK OK: %.2f s of 2 s kept", seconds)); exit(0)
    } else {
        print(String(format: "CORE CHECK FAILED: only %.3f s of 2 s kept", seconds)); exit(1)
    }
}
RunLoop.main.run()
