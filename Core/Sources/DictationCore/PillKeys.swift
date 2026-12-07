import Foundation

/// The two keys of the pill that shows after a dictation (Mac). Held with Control and Option.
/// The "global-key:" marks let AMS Code Check see these keys (it warns when two apps share one).
/// Matched by the key's place on the keyboard (its key code), so the labels are right for the Swedish layout.
public enum PillKeys {
    /// Z — Undo.
    public static let undo: Int64 = 6   // global-key: ⌃⌥Z Undo in the pill
    /// Ä, the key right of Ö — Fix a word. Until 0.16.2 this was F (key code 3), which is also
    /// AMS Hand Over's "Capture full screen" key, so one press set off both apps.
    public static let fix: Int64 = 39   // global-key: ⌃⌥Ä Fix a word in the pill
    public static let undoLabel = "⌃⌥Z"
    public static let fixLabel = "⌃⌥Ä"

    public static func isPillKey(_ code: Int64) -> Bool { code == undo || code == fix }
}
