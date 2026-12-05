import EventKit

extension HolidayDedup {
    static func filterEventKitHolidays(_ events: [EKEvent], calendar: Calendar = .current) -> [EKEvent] {
        removingDuplicates(events, calendar: calendar) { event in
            guard event.isAllDay, let source = event.calendar,
                  source.isSubscribed || !source.allowsContentModifications,
                  isHolidayCalendar(source.title),
                  let title = event.title, let date = event.startDate else { return nil }
            return Candidate(title: title, date: date, calendarIdentifier: source.calendarIdentifier)
        }
    }
}
