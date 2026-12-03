import EventKit
import UIKit

enum CalendarSource {
    static func snapshot(from store: EKEventStore, at now: Date) -> TodaySnapshot {
        let calendar = Calendar.current
        let day = calendar.dateInterval(of: .day, for: now)!
        let predicate = store.predicateForEvents(withStart: day.start, end: day.end, calendars: nil)
        let events = store.events(matching: predicate).compactMap { event -> TodayEvent? in
            guard let start = event.startDate, let end = event.endDate,
                  start < day.end, end > day.start || start == day.start else { return nil }
            let title = event.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return TodayEvent(title: title.isEmpty ? "Без названия" : title,
                              start: start, end: end, allDay: event.isAllDay,
                              colorHex: hexColor(event.calendar.cgColor))
        }
        return TodaySnapshot(date: day.start, events: events.sorted(by: TodayEvent.precedes), writtenAt: now)
    }

    private static func hexColor(_ cgColor: CGColor?) -> String {
        guard let cgColor else { return "#24675D" }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(cgColor: cgColor).getRed(&r, green: &g, blue: &b, alpha: &a) else { return "#24675D" }
        let bytes = [r, g, b].map { Int((min(1, max(0, $0)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", bytes[0], bytes[1], bytes[2])
    }
}
