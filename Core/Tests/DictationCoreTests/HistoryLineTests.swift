import XCTest
@testable import DictationCore

final class HistoryLineTests: XCTestCase {
    func testTimeTodayDayBeforeAndShortened() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 16, minute: 0))!
        let today = TextEntry(text: "Hej Annika,\nvi ses på Brixtorp.", raw: "", language: .sv, style: .tidied, device: "Mac",
                              date: calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 14, minute: 5))!)
        XCTAssertEqual(HistoryLine.line(for: today, now: now, calendar: calendar), "14:05  Hej Annika, vi ses på Brixtorp.")
        let long = TextEntry(text: String(repeating: "word ", count: 20), raw: "", language: .en, style: .tidied, device: "Mac",
                             date: calendar.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 9))!)
        let line = HistoryLine.line(for: long, now: now, calendar: calendar)
        XCTAssertTrue(line.hasPrefix("28 Nov  word"))
        XCTAssertTrue(line.hasSuffix("…"))
        XCTAssertLessThanOrEqual(line.count, "28 Nov  ".count + HistoryLine.longest)
    }
}
