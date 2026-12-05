import EventKit
import UIKit

enum CalendarSource {
    static func snapshot(from store: EKEventStore, at now: Date, calendar: Calendar = .current,
                         hideDuplicateHolidays: Bool = false) -> TodaySnapshot {
        guard let day = calendar.dateInterval(of: .day, for: now) else {
            return TodaySnapshot(date: now, events: [], writtenAt: now)
        }
        let events = Self.events(from: store, in: day, calendar: calendar, hideDuplicateHolidays: hideDuplicateHolidays)
        return TodaySnapshot(date: day.start, events: events.sorted(by: TodayEvent.precedes), writtenAt: now)
    }

    static func matchingEvents(from store: EKEventStore, in interval: DateInterval,
                               calendar: Calendar, hideDuplicateHolidays: Bool) -> [EKEvent] {
        let predicate = store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: nil)
        let matches = store.events(matching: predicate).filter { event in
            guard let start = event.startDate, let end = event.endDate, start < interval.end else { return false }
            return end > interval.start || start >= interval.start
        }
        return hideDuplicateHolidays ? HolidayDedup.filterEventKitHolidays(matches, calendar: calendar) : matches
    }

    static func events(from store: EKEventStore, in interval: DateInterval, calendar: Calendar = .current,
                       hideDuplicateHolidays: Bool = false) -> [TodayEvent] {
        matchingEvents(from: store, in: interval, calendar: calendar, hideDuplicateHolidays: hideDuplicateHolidays).map { event in
            let title = event.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return TodayEvent(title: title.isEmpty ? String(localized: "Без названия") : title,
                              start: event.startDate, end: event.endDate, allDay: event.isAllDay,
                              colorHex: hexColor(event.calendar?.cgColor))
        }
    }

    static func hexColor(_ cgColor: CGColor?) -> String {
        guard let cgColor else { return "#24675D" }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(cgColor: cgColor).getRed(&r, green: &g, blue: &b, alpha: &a) else { return "#24675D" }
        let bytes = [r, g, b].map { Int((min(1, max(0, $0)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", bytes[0], bytes[1], bytes[2])
    }
}
