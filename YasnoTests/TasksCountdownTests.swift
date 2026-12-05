import Foundation
import XCTest
@testable import Yasno

final class TasksCountdownTests: XCTestCase {
    private func calendar(_ zone: String) -> Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: zone)!
        return result
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0,
                      in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private let holiday = CountdownMetadata(id: UUID(), emoji: "🌴", color: .ocean)

    private func event(_ date: Date, metadata: CountdownMetadata? = nil) -> CountdownOccurrence {
        CountdownOccurrence(title: "Отпуск", date: date, metadata: metadata ?? holiday)
    }

    func testSpringDayAndMidnight() {
        let ny = calendar("America/New_York")
        let vacation = event(date(2026, 3, 9, in: ny))
        XCTAssertEqual(vacation.days(at: date(2026, 3, 7, 23, 59, in: ny), calendar: ny), 2)
        XCTAssertEqual(vacation.days(at: date(2026, 3, 8, in: ny), calendar: ny), 1)
        XCTAssertEqual(vacation.label(at: date(2026, 3, 8, 23, 59, in: ny), calendar: ny), "1 день")
        XCTAssertEqual(vacation.label(at: date(2026, 3, 9, in: ny), calendar: ny), "Сегодня")
        XCTAssertEqual(vacation.label(at: date(2026, 3, 9, 23, 59, in: ny), calendar: ny), "Сегодня")
    }

    func testTheSameInstantsUseTheReadersTimeZone() {
        let utc = calendar("UTC")
        let ny = calendar("America/New_York")
        let now = date(2026, 1, 2, 1, in: utc)
        let vacation = event(date(2026, 1, 2, 10, in: utc))
        XCTAssertEqual(vacation.days(at: now, calendar: utc), 0)
        XCTAssertEqual(vacation.days(at: now, calendar: ny), 1)
    }

    func testFallBackCountsCalendarDays() {
        let ny = calendar("America/New_York")
        let vacation = event(date(2026, 11, 2, in: ny))
        XCTAssertEqual(vacation.days(at: date(2026, 11, 1, in: ny), calendar: ny), 1)
    }

    func testRepeatAdvancesAndOneOffMovesToArchive() {
        let ru = calendar("Europe/Moscow")
        let first = date(2026, 6, 12, in: ru)
        let next = date(2027, 6, 12, in: ru)
        let birthday = CountdownMetadata(id: UUID(), emoji: "🎂", color: .rose)
        let occurrences = [event(next, metadata: birthday), event(first), event(first, metadata: birthday)]
        let onDay = CountdownOccurrence.cards(from: occurrences, at: date(2026, 6, 12, 23, 59, in: ru), calendar: ru)
        XCTAssertEqual(onDay.upcoming.map(\.date), [first, first])
        XCTAssertTrue(onDay.archive.isEmpty)
        let after = CountdownOccurrence.cards(from: occurrences, at: date(2026, 6, 13, in: ru), calendar: ru)
        XCTAssertEqual(after.upcoming.map(\.id), [birthday.id])
        XCTAssertEqual(after.upcoming.map(\.date), [next])
        XCTAssertEqual(after.archive.map(\.id), [holiday.id])
    }

    func testFinishedSeriesUsesLastActualOccurrence() {
        let utc = calendar("UTC")
        let latest = date(2024, 2, 29, in: utc)
        let events = [event(latest), event(date(2020, 2, 29, in: utc))]
        let cards = CountdownOccurrence.cards(from: events, at: date(2025, 1, 1, in: utc), calendar: utc)
        XCTAssertTrue(cards.upcoming.isEmpty)
        XCTAssertEqual(cards.archive.map(\.date), [latest])
    }

    func testAlarmFallsOnChosenCalendarDayAcrossClockChanges() throws {
        let ny = calendar("America/New_York")
        let examples = [(date(2026, 3, 9, in: ny), date(2026, 3, 7, 9, in: ny)),
                        (date(2026, 11, 2, in: ny), date(2026, 10, 31, 9, in: ny))]
        for (start, expected) in examples {
            let offset = try XCTUnwrap(CountdownOccurrence.alarmOffset(daysBefore: 2, event: start, calendar: ny))
            XCTAssertEqual(start.addingTimeInterval(offset), expected)
        }
    }

    func testDayLabelsForCardAndLockScreen() {
        let utc = calendar("UTC")
        let now = date(2026, 1, 1, in: utc)
        for (count, label) in [(1, "1 день"), (2, "2 дня"), (11, "11 дней"), (12, "12 дней"), (21, "21 день")] {
            let vacation = event(date(2026, 1, 1 + count, in: utc))
            XCTAssertEqual(vacation.label(at: now, calendar: utc), label)
            XCTAssertEqual(vacation.label(at: now, calendar: utc, compact: true), "\(count) дн.")
        }
    }

    func testMetadataRoundTripWithAdditionalNoteText() throws {
        let note = try holiday.note()
        XCTAssertEqual(CountdownMetadata.read(note), holiday)
        XCTAssertEqual(CountdownMetadata.read("Билеты куплены\n" + note + "\nОбратный рейс вечером"), holiday)
    }

    func testInvalidNotesAndUnknownVersionsAreIgnored() throws {
        XCTAssertNil(CountdownMetadata.read(nil))
        XCTAssertNil(CountdownMetadata.read("Семейная поездка"))
        XCTAssertNil(CountdownMetadata.read("yasno.countdown.v1 {}"))
        let newer = try holiday.note().replacingOccurrences(of: "countdown.v1", with: "countdown.v2")
        XCTAssertNil(CountdownMetadata.read(newer))
    }

    func testFloatingDateAndTimedReminderAfterChangingZones() throws {
        let la = calendar("America/Los_Angeles")
        let tokyo = calendar("Asia/Tokyo")
        var fields = DateComponents(calendar: tokyo, timeZone: tokyo.timeZone, year: 2026, month: 6, day: 12)
        XCTAssertEqual(DatedReminder.dueDate(fields, in: la), date(2026, 6, 12, in: la))
        fields.hour = 9
        XCTAssertEqual(DatedReminder.dueDate(fields, in: la), date(2026, 6, 11, 17, in: la))
        XCTAssertNil(DatedReminder.dueDate(DateComponents(), in: la))
    }

    func testGroupingAtMidnightAndOrderingWithinToday() {
        let ru = calendar("Europe/Moscow")
        func row(_ id: String, day: Int, hour: Int = 0) -> DatedReminder {
            DatedReminder(id: id, title: id, list: "Дом", due: date(2026, 12, day, hour, in: ru),
                          hasTime: true, writable: true)
        }
        let reminders = [row("Позже", day: 5, hour: 18), row("Завтра", day: 6),
                         row("Вчера", day: 4, hour: 23), row("Утро", day: 5, hour: 8)]
        let groups = DatedReminder.grouped(reminders, at: date(2026, 12, 5, 23, 59, in: ru), calendar: ru)
        XCTAssertEqual(groups[.today]?.map(\.id), ["Утро", "Позже"])
        XCTAssertEqual(groups[.upcoming]?.map(\.id), ["Завтра"])
        XCTAssertEqual(groups[.overdue]?.map(\.id), ["Вчера"])
        let midnight = DatedReminder.grouped(reminders, at: date(2026, 12, 6, in: ru), calendar: ru)
        XCTAssertEqual(midnight[.today]?.map(\.id), ["Завтра"])
        XCTAssertEqual(midnight[.overdue]?.map(\.id), ["Вчера", "Утро", "Позже"])
        XCTAssertNil(midnight[.upcoming])
    }
}
