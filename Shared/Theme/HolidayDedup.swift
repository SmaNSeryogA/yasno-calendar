import Foundation

enum HolidayDedup {
    struct Candidate {
        let title: String
        let date: Date
        let calendarIdentifier: String
    }

    private struct Key: Hashable {
        let title: String
        let day: Date
    }

    private static let matchingLocale = Locale(identifier: "en_US_POSIX")

    static func isHolidayCalendar(_ title: String) -> Bool {
        let name = title.folding(options: .caseInsensitive, locale: matchingLocale)
        return name.contains("holiday") || name.contains("праздник") || name.contains("праздничн")
    }

    // Keep the first calendar for each holiday. Repeated rows within that calendar are not cross-calendar duplicates.
    static func removingDuplicates<Event>(
        _ events: [Event],
        calendar: Calendar = .current,
        holiday: (Event) -> Candidate?
    ) -> [Event] {
        var firstCalendar: [Key: String] = [:]

        return events.filter { event in
            guard let candidate = holiday(event) else { return true }
            let title = candidate.title.trimmingCharacters(in: .whitespacesAndNewlines)
                .folding(options: .caseInsensitive, locale: matchingLocale)
            guard !title.isEmpty else { return true }

            let key = Key(title: title, day: calendar.startOfDay(for: candidate.date))
            if let winner = firstCalendar[key] {
                return winner == candidate.calendarIdentifier
            }
            firstCalendar[key] = candidate.calendarIdentifier
            return true
        }
    }
}
