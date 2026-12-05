import EventKit
import UIKit

enum CalendarSource {
    static func snapshot(from store: EKEventStore, at now: Date) -> TodaySnapshot {
        let calendar = Calendar.current
        let day = calendar.dateInterval(of: .day, for: now)!
        let events = Self.events(from: store, in: day)
        return TodaySnapshot(date: day.start, events: events.sorted(by: TodayEvent.precedes), writtenAt: now)
    }

    static func events(from store: EKEventStore, in interval: DateInterval) -> [TodayEvent] {
        let predicate = store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: nil)
        return store.events(matching: predicate).compactMap { event -> TodayEvent? in
            guard let start = event.startDate, let end = event.endDate,
                  start < interval.end, end > interval.start || start == interval.start else { return nil }
            let title = event.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return TodayEvent(title: title.isEmpty ? "Без названия" : title,
                              start: start, end: end, allDay: event.isAllDay,
                              colorHex: hexColor(event.calendar.cgColor))
        }
    }

    private static func hexColor(_ cgColor: CGColor?) -> String {
        guard let cgColor else { return "#24675D" }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(cgColor: cgColor).getRed(&r, green: &g, blue: &b, alpha: &a) else { return "#24675D" }
        let bytes = [r, g, b].map { Int((min(1, max(0, $0)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", bytes[0], bytes[1], bytes[2])
    }
}
