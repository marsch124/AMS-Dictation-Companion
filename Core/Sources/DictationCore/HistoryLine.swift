import Foundation

/// 0.4.3: one line per text in the menu-bar History: the time (or the day, when not today) and the start of the text.
public enum HistoryLine {
    public static let longest = 45
    public static let count = 10

    public static func line(for entry: TextEntry, now: Date = Date(), calendar: Calendar = .current) -> String {
        let flat = entry.text.split(whereSeparator: \.isNewline).joined(separator: " ")
        let words = flat.count > longest ? String(flat.prefix(longest - 1)).trimmingCharacters(in: .whitespaces) + "…" : flat
        let format = DateFormatter()
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        format.locale = Locale(identifier: "en_GB")
        format.dateFormat = calendar.isDate(entry.date, inSameDayAs: now) ? "HH:mm" : "d MMM"
        return format.string(from: entry.date) + "  " + words
    }
}
