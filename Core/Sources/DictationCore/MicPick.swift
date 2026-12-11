import Foundation

/// 0.17: which microphone Dictation listens with, and what a sound check found.
public enum MicPick {
    /// One microphone the Mac offers.
    public struct Mic: Equatable, Sendable {
        public let id: String
        public let name: String
        public let isBuiltIn: Bool
        public init(id: String, name: String, isBuiltIn: Bool) {
            self.id = id; self.name = name; self.isBuiltIn = isBuiltIn
        }
    }

    /// The microphone to use. `choice` is the stored "builtIn", "system" or "device";
    /// `chosenID` the microphone picked by hand; `systemID` the one the Mac's Sound settings use.
    /// A picked microphone that is gone falls back to the Mac's own, then to the Sound settings' one.
    public static func resolve(choice: String, chosenID: String?, mics: [Mic], systemID: String?) -> String? {
        let builtIn = mics.first { $0.isBuiltIn }?.id
        let system = systemID.flatMap { id in mics.contains { $0.id == id } ? id : nil }   // for the fallbacks
        switch choice {
        case "device":
            if let chosenID, mics.contains(where: { $0.id == chosenID }) { return chosenID }
            return builtIn ?? system ?? mics.first?.id
        case "system":
            // The Sound settings' choice wins even when it is not in the list (a virtual or combined device).
            return systemID ?? builtIn ?? mics.first?.id
        default:
            return builtIn ?? system ?? mics.first?.id
        }
    }

    /// 0.19: is the app listening with another microphone than the one picked by hand (it is not connected)?
    public static func isNotYourPick(choice: String, chosenID: String?, usedID: String?) -> Bool {
        guard choice == "device", let chosenID, !chosenID.isEmpty else { return false }
        return usedID != chosenID
    }

    /// 0.19: the short name in the microphone pill: "MacBook Pro Microphone" → "MacBook Pro mic",
    /// "AirPods Max - Find My" → "AirPods Max"; at most 22 letters.
    public static func shortName(_ name: String) -> String {
        var short = name
        if let cut = short.range(of: " - ") { short = String(short[..<cut.lowerBound]) }
        short = short.replacingOccurrences(of: " Microphone", with: " mic")
        short = short.trimmingCharacters(in: .whitespaces)
        return short.count > 22 ? String(short.prefix(21)) + "…" : short
    }

    /// What a 2-second sound check heard.
    public enum Verdict: Equatable, Sendable {
        case clear, quiet, silent
        public var words: String {
            switch self {
            case .clear: return "Heard you clearly"
            case .quiet: return "Very quiet — speak closer to the microphone"
            case .silent: return "No sound — is the microphone muted, or the wrong one?"
            }
        }
    }

    /// Below this the voice was too faint to dictate well.
    public static let quietBelow: Float = -45
    /// Below this nothing was heard at all (the same limit dictation uses).
    public static let silentBelow: Float = -70

    /// `peak` = the loudest moment in decibels (-160 = nothing).
    public static func verdict(peak: Float) -> Verdict {
        if peak < silentBelow { return .silent }
        if peak < quietBelow { return .quiet }
        return .clear
    }
}
