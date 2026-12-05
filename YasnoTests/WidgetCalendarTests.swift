import Foundation
import XCTest

final class WidgetCalendarTests: XCTestCase {
    private let layout = WidgetCalendar(timeZone: TimeZone(identifier: "America/New_York")!)

    private func date(_ y: Int, _ m: Int, _ d: Int, _ hour: Int = 0) -> Date {
        layout.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private func event(_ title: String, _ start: Date, _ end: Date, allDay: Bool = false) -> TodayEvent {
        TodayEvent(title: title, start: start, end: end, allDay: allDay, colorHex: "#24675D")
    }

    func testMiniMonthHasThreeMondayToSundayWeeksAcrossNewYear() {
        let now = date(2027, 1, 1, 14)
        let days = layout.miniMonth(now)
        XCTAssertEqual(days.count, 21)
        XCTAssertEqual(days.first, date(2026, 12, 21))
        XCTAssertEqual(days.last, date(2027, 1, 10))
        XCTAssertEqual(days[7 + 4], layout.day(now))
        XCTAssertEqual(days.map(layout.weekdayIndex), Array(repeating: Array(0..<7), count: 3).flatMap { $0 })
    }

    func testWeekAcrossDSTEndsOnLocalSunday() {
        let days = layout.week(date(2026, 3, 8, 12))
        XCTAssertEqual(days, (2...8).map { date(2026, 3, $0) })
        let midnight = layout.day(days[6], plus: 1)
        XCTAssertEqual(midnight, date(2026, 3, 9))
        XCTAssertEqual(midnight.timeIntervalSince(days[6]), 23 * 3600)
    }

    func testMonthGridsIncludeLeapDayAndSixthRow() {
        let grid = layout.monthGrid(date(2032, 2, 29))
        XCTAssertEqual(grid.count, 35)
        XCTAssertEqual(grid.first, date(2032, 1, 26))
        XCTAssertEqual(grid.last, date(2032, 2, 29))
        let august = layout.monthGrid(date(2026, 8, 31))
        XCTAssertEqual(august.count, 42)
        XCTAssertEqual(august.first, date(2026, 7, 27))
        XCTAssertEqual(august.last, date(2026, 9, 6))
    }

    func testFourWeekFebruaryAndMonthPagingFromLastDay() {
        XCTAssertEqual(layout.monthGrid(date(2021, 2, 18)).count, 28)
        XCTAssertEqual(layout.month(date(2024, 1, 31), plus: 1), date(2024, 2, 1))
        XCTAssertEqual(layout.month(date(2026, 1, 1), plus: -1), date(2025, 12, 1))
    }

    func testDayDotsAndWeekColumnsUseExclusiveEndAndCarryOver() {
        let monday = date(2026, 12, 7)
        let tuesday = layout.day(monday, plus: 1)
        let holiday = event("Праздник", monday, tuesday, allDay: true)
        let overnight = event("Поезд", date(2026, 12, 7, 23), date(2026, 12, 8, 6))
        let instant = event("Звонок", tuesday, tuesday)
        let events = [instant, overnight, holiday]
        let byDay = layout.week(tuesday).map { layout.events(on: $0, in: events).map(\.title) }
        XCTAssertEqual(byDay, [["Праздник", "Поезд"], ["Поезд", "Звонок"], [], [], [], [], []])
    }

    func testThreeNearestIncludeHolidayAndIgnoreEndedEvents() {
        let now = date(2026, 12, 7, 12)
        let allDay = event("День города", date(2026, 12, 7), date(2026, 12, 8), allDay: true)
        let tomorrow = event("Выходной", date(2026, 12, 8), date(2026, 12, 9), allDay: true)
        let visit = event("Приём", date(2026, 12, 7, 13), date(2026, 12, 7, 14))
        let ended = event("Обед", date(2026, 12, 7, 11), now)
        let later = event("Репетиция", date(2026, 12, 9, 10), date(2026, 12, 9, 11))
        XCTAssertEqual(layout.nearest([tomorrow, later, visit, ended, allDay], at: now).map(\.title),
                       ["День города", "Приём", "Выходной"])
        XCTAssertEqual(layout.nearest([visit, tomorrow], at: visit.start.addingTimeInterval(60)), [visit, tomorrow])
        XCTAssertEqual(layout.nearest([], at: now), [])
    }

    func testCountdownKeepsLookingDuringAnAllDayHoliday() {
        let noon = date(2026, 12, 7, 12)
        let holiday = event("Праздник", layout.day(noon), layout.day(noon, plus: 1), allDay: true)
        let meeting = event("Встреча", date(2026, 12, 7, 13), date(2026, 12, 7, 14))
        XCTAssertEqual(layout.nextEvent([holiday, meeting], at: noon), meeting)
        XCTAssertEqual(layout.nextEvent([holiday], at: noon), holiday)
        XCTAssertNil(layout.nextEvent([meeting], at: meeting.end))
    }

    func testTimelineIncludesStartEndAndLocalMidnightWithoutDuplicates() {
        let now = date(2026, 3, 8)
        let noon = date(2026, 3, 8, 12)
        let evening = date(2026, 3, 8, 16)
        let midnight = date(2026, 3, 9)
        let events = [event("Праздник", now, midnight, allDay: true),
                      event("Приём", noon, evening), event("Обед", noon, evening),
                      event("Завтра", midnight, date(2026, 3, 9, 15))]
        XCTAssertEqual(layout.timelineDates(from: now, events: events), [now, noon, evening, midnight])
    }
}
