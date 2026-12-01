import Foundation

/// 0.4.2: the Mac types the text in instead of pasting it, so the owner's clipboard is never touched.
/// macOS takes at most 20 UTF-16 letters per typed event, and a line break must be a key of its own
/// (Shift-Return, so a chat app makes a new line instead of sending).
public enum TypingPlan {
    public enum Step: Equatable, Sendable {
        case text(String)
        case newLine
    }

    public static let chunk = 20

    public static func steps(for text: String) -> [Step] {
        var steps: [Step] = []
        var current = ""
        func flush() { if !current.isEmpty { steps.append(.text(current)); current = "" } }
        for character in text {
            if character.isNewline {
                flush()
                steps.append(.newLine)
                continue
            }
            if current.utf16.count + String(character).utf16.count > chunk { flush() }
            current.append(character)
        }
        flush()
        return steps
    }
}
