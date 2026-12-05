import Foundation
import XCTest
@testable import Yasno

final class DigestTests: XCTestCase {
    private let midnight = Date(timeIntervalSince1970: 1_704_067_200)
    private let copy = DigestText.Copy(freeDay: "Свободный день", allDay: "Весь день")

    private func hour(_ value: Int) -> Date {
        midnight.addingTimeInterval(TimeInterval(value * 3_600))
    }

    private func event(_ title: String, at start: Int, allDay: Bool = false) -> Yasno.TodayEvent {
        Yasno.TodayEvent(title: title, start: hour(start), end: hour(allDay ? start + 24 : start + 1),
                         allDay: allDay, colorHex: "#000000")
    }

    func testSortsAllDayThenTimedEventsAndUsesSuppliedTimeFormat() {
        let events = [event("Обед", at: 12), event("Поездка", at: 0, allDay: true),
                      event("Звонок", at: 8)]
        let body = DigestText.body(events: events, showFreeDay: false, copy: copy) {
            $0 == self.hour(8) ? "08:00" : "12:00"
        }
        XCTAssertEqual(body, "Весь день · Поездка\n08:00 · Звонок\n12:00 · Обед")
    }

    func testEmptyDayFollowsPreference() {
        XCTAssertNil(DigestText.body(events: [], showFreeDay: false, copy: copy, formatTime: { _ in "" }))
        XCTAssertEqual(DigestText.body(events: [], showFreeDay: true, copy: copy, formatTime: { _ in "" }),
                       "Свободный день")
    }

    func testMorningUsesTodayAndEveningUsesTomorrow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let options = DigestPreferences(morning: .init(enabled: true, hour: 8, minute: 0),
                                        evening: .init(enabled: true, hour: 20, minute: 0))
        let deliveries = DigestPlan.deliveries(after: hour(7), days: 1, options: options, calendar: calendar)
        XCTAssertEqual(deliveries.map(\.fireAt), [hour(8), hour(20)])
        XCTAssertEqual(deliveries.map(\.agendaDay), [hour(0), hour(24)])
    }

    func testDoesNotSchedulePastTimeOrDisabledSlot() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let options = DigestPreferences(morning: .init(enabled: true, hour: 8, minute: 0))
        XCTAssertTrue(DigestPlan.deliveries(after: hour(8), days: 1, options: options, calendar: calendar).isEmpty)
    }

    func testSpringClockChangeKeepsDeliveryOnSameDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: 3, day: 10)))
        let options = DigestPreferences(morning: .init(enabled: true, hour: 2, minute: 30))
        let delivery = try XCTUnwrap(DigestPlan.deliveries(after: start, days: 1, options: options,
                                                         calendar: calendar).first)
        XCTAssertEqual(delivery.agendaDay, start)
        XCTAssertTrue(calendar.isDate(delivery.fireAt, inSameDayAs: start))
        XCTAssertEqual(calendar.component(.hour, from: delivery.fireAt), 3)
    }
}
