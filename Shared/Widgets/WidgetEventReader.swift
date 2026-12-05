import EventKit
import OSLog

enum WidgetEventReader {
    private static let logger = Logger(subsystem: "ru.yasno.calendar", category: "WidgetCalendar")

    static var hasAccess: Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        if status != .fullAccess {
            logger.notice("Нет полного доступа к календарю, статус \(status.rawValue, privacy: .public)")
        }
        return status == .fullAccess
    }

    /// nil означает отсутствие доступа. Пустой массив означает доступный пустой календарь.
    static func read(dates: DateInterval, lookAhead: Bool, midnight: Date,
                     layout: WidgetCalendar) -> [TodayEvent]? {
        guard hasAccess else { return nil }
        let store = EKEventStore()
        var events = CalendarSource.events(from: store, in: dates)
        guard lookAhead else { return events }

        // Запас после полуночи нужен для последней записи таймлайна.
        // В спокойном календаре ищем дальше, в занятом хватает первого окна.
        var end = dates.end
        for months in [1, 3, 12, 48] {
            if layout.nearest(events, at: midnight).count == 3,
               events.contains(where: { $0.start > midnight }) { break }
            let next = layout.calendar.date(byAdding: .month, value: months, to: midnight)!
            guard next > end else { continue }
            let more = CalendarSource.events(from: store, in: DateInterval(start: end, end: next))
            // Переходящее через границу событие уже пришло в предыдущем окне.
            let starts = more.filter { $0.start >= end }
            events += layout.nearest(starts, at: midnight)
            end = next
        }
        return events
    }
}
