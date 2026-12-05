import Foundation
import XCTest
@testable import Yasno

final class HolidayDedupTests: XCTestCase {
    private struct Item {
        let id: String
        let candidate: HolidayDedup.Candidate?
    }

    private let midnight = Date(timeIntervalSince1970: 1_704_067_200)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 3 * 3_600)!
        return calendar
    }

    private func holiday(_ id: String, _ source: String, title: String = "Новый год", hours: Double = 0) -> Item {
        Item(id: id, candidate: .init(title: title, date: midnight.addingTimeInterval(hours * 3_600),
                                       calendarIdentifier: source))
    }

    func testCoalescesMatchingTitlesFromDifferentCalendarsOnOneLocalDay() {
        let input = [holiday("a", "RU", hours: -2), holiday("b", "US", title: "  НОВЫЙ ГОД  ", hours: 20)]
        let output = HolidayDedup.removingDuplicates(input, calendar: calendar, holiday: { $0.candidate })
        XCTAssertEqual(output.map(\.id), ["a"])
    }

    func testKeepsRowsFromOriginalCalendarAndNonHolidayEvents() {
        let input = [holiday("a", "RU"), holiday("b", "US"), holiday("c", "RU"),
                     Item(id: "meeting", candidate: nil), holiday("d", "US")]
        let output = HolidayDedup.removingDuplicates(input, calendar: calendar, holiday: { $0.candidate })
        XCTAssertEqual(output.map(\.id), ["a", "c", "meeting"])
    }

    func testKeepsDifferentTitlesAndLocalDates() {
        let input = [holiday("a", "RU"), holiday("b", "US", title: "Рождество"),
                     holiday("c", "US", hours: 21)]
        let output = HolidayDedup.removingDuplicates(input, calendar: calendar, holiday: { $0.candidate })
        XCTAssertEqual(output.map(\.id), ["a", "b", "c"])
    }

    func testHolidayCalendarNamesSupportRussianAndEnglish() {
        XCTAssertTrue(HolidayDedup.isHolidayCalendar("Праздники России"))
        XCTAssertTrue(HolidayDedup.isHolidayCalendar("US Holidays"))
        XCTAssertFalse(HolidayDedup.isHolidayCalendar("Дни рождения"))
        XCTAssertFalse(HolidayDedup.isHolidayCalendar("Fixtures"))
    }
}
