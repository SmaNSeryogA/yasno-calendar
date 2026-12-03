import Foundation
import XCTest

final class TodaySnapshotTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_704_067_200) // 01.01.2024, 00:00 UTC
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func hour(_ value: Int) -> Date {
        day.addingTimeInterval(TimeInterval(value * 3600))
    }

    private func event(_ title: String, _ start: Int, _ end: Int, allDay: Bool = false) -> TodayEvent {
        TodayEvent(title: title, start: hour(start), end: hour(end), allDay: allDay, colorHex: "#27685F")
    }

    private func snapshot(_ events: [TodayEvent]) -> TodaySnapshot {
        TodaySnapshot(date: day, events: events, writtenAt: hour(12))
    }

    private func upcoming(_ events: [TodayEvent]) -> [String] {
        snapshot(events).upcoming(at: hour(12), calendar: calendar).map(\.title)
    }

    func testEmptyDay() {
        XCTAssertEqual(upcoming([]), [])
    }

    func testFinishedEventsDisappearAtTheirEnd() {
        XCTAssertEqual(upcoming([event("Утро", 8, 9), event("Обед", 11, 12)]), [])
    }

    func testAllDayThenOngoingThenNearestFutureEvent() {
        let events = [event("Вечер", 18, 19), event("Прогулка", 13, 14),
                      event("Поездка", 0, 24, allDay: true), event("Встреча", 11, 13)]
        XCTAssertEqual(upcoming(events), ["Поездка", "Встреча", "Прогулка"])
    }

    func testOvernightEventAndNextDayBoundary() {
        XCTAssertEqual(upcoming([event("Ночная смена", -2, 14), event("Завтра", 24, 25)]), ["Ночная смена"])
    }

    func testPreviousSnapshotExpiresEvenIfEventContinues() {
        let previous = snapshot([event("Отпуск", 0, 48, allDay: true)])
        XCTAssertTrue(previous.upcoming(at: hour(24), calendar: calendar).isEmpty)
    }

    func testEqualTimesHaveAStableOrder() {
        XCTAssertEqual(upcoming([event("Б", 14, 15), event("А", 14, 15)]), ["А", "Б"])
    }

    func testJSONRoundTripPreservesDatesAndCalendarColor() throws {
        let original = snapshot([event("Встреча", 13, 14)])
        XCTAssertEqual(try TodaySnapshot.decode(original.encoded()), original)
    }

    func testInvalidJSONThrows() {
        XCTAssertThrowsError(try TodaySnapshot.decode(Data("{}".utf8)))
    }
}
