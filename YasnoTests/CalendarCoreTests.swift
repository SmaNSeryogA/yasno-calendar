import EventKit
import XCTest

final class CalendarCoreTests: XCTestCase {
    private let layout = CalendarLayout(timeZone: TimeZone(secondsFromGMT: 0)!)
    private let sunday = Date(timeIntervalSince1970: 1_707_609_600) // 11.02.2024 UTC

    func testAccessRoutesForReadWriteCalendar() {
        XCTAssertEqual(CalendarAccess(.denied), .settings)
        XCTAssertEqual(CalendarAccess(.restricted), .settings)
        XCTAssertEqual(CalendarAccess(.notDetermined), .request)
        XCTAssertEqual(CalendarAccess(.writeOnly), .request)
        XCTAssertEqual(CalendarAccess(.fullAccess), .calendar)
    }

    func testFebruaryGridIncludesLeapDayAndAdjacentMonths() {
        let days = layout.days(for: sunday, mode: .month, count: 7)
        XCTAssertEqual(days.count, 42)
        XCTAssertEqual(Set(days).count, 42)
        XCTAssertEqual(layout.calendar.locale?.identifier, "ru_RU")
        XCTAssertEqual(layout.calendar.component(.weekday, from: days[0]), 2)
        XCTAssertEqual(layout.calendar.component(.day, from: days[0]), 29)
        XCTAssertEqual(layout.calendar.component(.month, from: days[0]), 1)
        XCTAssertEqual(layout.calendar.component(.day, from: days[31]), 29)
        XCTAssertEqual(layout.calendar.component(.day, from: days[41]), 10)
    }

    func testMonthAndWeekUseTheSelectedFirstWeekday() {
        var calendar = layout.calendar
        calendar.firstWeekday = 1
        let sundayFirst = CalendarLayout(calendar: calendar)
        XCTAssertEqual(sundayFirst.days(for: sunday, mode: .week, count: 7).first, sunday)
        let month = sundayFirst.days(for: sunday, mode: .month, count: 7)
        XCTAssertEqual(month.prefix(7).map { calendar.component(.weekday, from: $0) }, [1, 2, 3, 4, 5, 6, 7])
    }

    func testWeekLengthsAndZoomBoundaries() {
        for count in [7, 5, 3] {
            let days = layout.days(for: sunday, mode: .week, count: count)
            XCTAssertEqual(days.count, count)
            XCTAssertEqual(layout.calendar.component(.weekday, from: days[0]), count == 3 ? 1 : 2)
        }
        XCTAssertEqual(layout.days(for: sunday, mode: .day, count: 7), [sunday])
        XCTAssertEqual(CalendarMode.month.zoom(1.4), .week)
        XCTAssertEqual(CalendarMode.week.zoom(1.4), .day)
        XCTAssertEqual(CalendarMode.day.zoom(0.7), .week)
        XCTAssertEqual(CalendarMode.week.zoom(0.7), .month)
        XCTAssertEqual(CalendarMode.day.zoom(1.4), .day)
        XCTAssertEqual(CalendarMode.week.zoom(1.05), .week)
    }

    func testDayClipsOvernightAndPacksChainedOverlaps() {
        let day = layout.dayInterval(sunday)
        let events = [event("А", -1, 2), event("Б", 1, 3), event("В", 2, 4), event("Г", 4, 5),
                      event("Вчера", -3, 0), event("Завтра", 24, 25), event("Весь день", 0, 24, allDay: true),
                      event("Ночь", 23, 25)]
        let slots = dayPlacements(events, in: day)
        XCTAssertEqual(slots.map { $0.event.title }, ["А", "Б", "В", "Г", "Ночь"])
        XCTAssertEqual(slots.map(\.column), [0, 1, 0, 0, 0])
        XCTAssertEqual(slots.map(\.columns), [2, 2, 2, 1, 1])
        XCTAssertEqual(slots.first?.start, 0)
        XCTAssertEqual(slots.last?.end, 24 * 3600)
    }

    func testMinimumTouchHeightAllocatesSeparateColumns() {
        let short = [event("А", 1, 1.1), event("Б", 1.2, 1.3), event("В", 1.3, 1.4)]
        let slots = dayPlacements(short, in: layout.dayInterval(sunday), minimumDuration: 1800)
        XCTAssertEqual(slots.map(\.columns), [3, 3, 3])
        XCTAssertEqual(Set(slots.map(\.column)).count, 3)
    }

    func testSpringAndAutumnWeeksKeepLocalMidnight() throws {
        let local = CalendarLayout(timeZone: try XCTUnwrap(TimeZone(identifier: "Europe/Berlin")))
        for (month, date, hours) in [(3, 31, 23), (10, 27, 25)] {
            let transition = try XCTUnwrap(local.calendar.date(from: DateComponents(year: 2024, month: month, day: date)))
            let days = local.days(for: transition, mode: .week, count: 3)
            XCTAssertEqual(days[1].timeIntervalSince(days[0]), Double(hours * 3600))
            XCTAssertEqual(local.calendar.component(.hour, from: days[1]), 0)
        }
    }

    private func event(_ name: String, _ start: Double, _ end: Double, allDay: Bool = false) -> CalendarEvent {
        let calendar = EventCalendar(id: "local", title: "Личное", colorHex: "#BBC9DF", writable: true)
        let draft = EventDraft(title: name, start: sunday.addingTimeInterval(start * 3600),
                               end: sunday.addingTimeInterval(end * 3600), allDay: allDay, calendarID: calendar.id)
        return CalendarEvent(id: OccurrenceID(item: name, start: draft.start, calendar: calendar.id),
                             draft: draft, calendar: calendar, modified: nil, recurring: false)
    }
}
