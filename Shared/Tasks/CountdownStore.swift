import EventKit
import WidgetKit

actor CountdownStore {
    static let shared = CountdownStore()
    static let widgetKind = "YasnoCountdown"
    private static let name = "Важные даты"

    // Общие границы для выбора даты и чтения календаря. Дни рождения могут
    // начинаться задолго до установки приложения.
    static var dateRange: ClosedRange<Date> {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let first = calendar.date(from: DateComponents(year: 1900, month: 1, day: 1))!
        let last = calendar.date(from: DateComponents(year: 2100, month: 12, day: 31))!
        return first...last
    }

    private lazy var store = EKEventStore()

    private func sources(in store: EKEventStore) -> [EKSource] {
        let cloud = store.sources.filter {
            $0.sourceType == .calDAV && $0.title.caseInsensitiveCompare("iCloud") == .orderedSame
        }
        return cloud + store.sources.filter { $0.sourceType == .local }
    }

    private func writableCalendar(in store: EKEventStore) throws -> EKCalendar {
        let candidates = sources(in: store)
        let calendars = store.calendars(for: .event).filter { $0.title == Self.name && $0.allowsContentModifications }
        for source in candidates {
            if let existing = calendars.first(where: { $0.source?.sourceIdentifier == source.sourceIdentifier }) {
                return existing
            }
            let calendar = EKCalendar(for: .event, eventStore: store)
            calendar.title = Self.name
            calendar.source = source
            do {
                try store.saveCalendar(calendar, commit: true)
                return calendar
            } catch {
                _ = TaskDataError.createCalendar.logged(error)
            }
        }
        throw TaskDataError.createCalendar.logged()
    }

    func save(title: String, date: Date, metadata: CountdownMetadata, yearly: Bool, alarmDays: Int?) throws {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            throw TaskDataError.calendarAccess.logged()
        }
        let target = try writableCalendar(in: store)
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else {
            throw TaskDataError.saveCountdown.logged()
        }
        let event = EKEvent(eventStore: store)
        event.calendar = target
        event.title = title
        event.isAllDay = true
        event.startDate = start
        event.endDate = end
        if yearly {
            event.addRecurrenceRule(EKRecurrenceRule(recurrenceWith: .yearly, interval: 1, end: nil))
        }
        if let alarmDays {
            guard let offset = CountdownOccurrence.alarmOffset(daysBefore: alarmDays, event: start, calendar: calendar) else {
                throw TaskDataError.saveCountdown.logged()
            }
            event.addAlarm(EKAlarm(relativeOffset: offset))
        }
        do {
            event.notes = try metadata.note()
            try store.save(event, span: yearly ? .futureEvents : .thisEvent, commit: true)
        } catch {
            throw TaskDataError.saveCountdown.logged(error)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // Экран архива запрашивает прошлые даты отдельно. Виджету достаточно
    // ближайших серий, которые останутся в списке и после полуночи.
    func occurrences(at now: Date, includePast: Bool = false, widgetLimit: Int? = nil) throws -> [CountdownOccurrence] {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            throw TaskDataError.calendarAccess
        }
        let calendars = store.calendars(for: .event).filter { $0.title == Self.name }
        guard !calendars.isEmpty else { return [] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        // В конце диапазона захватываем и следующий високосный день.
        let end = max(calendar.date(byAdding: .day, value: 1, to: Self.dateRange.upperBound)!,
                      calendar.date(byAdding: .year, value: 9, to: today)!)
        var cursor = includePast ? min(Self.dateRange.lowerBound, today) : today
        var rows: [CountdownOccurrence] = []
        var upcomingIDs = Set<UUID>()
        while cursor < end {
            try Task.checkCancellation()
            // EventKit ограничивает период одного запроса четырьмя годами.
            let next = min(end, calendar.date(byAdding: .year, value: 3, to: cursor)!)
            let predicate = store.predicateForEvents(withStart: cursor, end: next, calendars: calendars)
            for event in store.events(matching: predicate) {
                guard let date = event.startDate, date >= cursor, date < next,
                      let metadata = CountdownMetadata.read(event.notes) else { continue }
                rows.append(CountdownOccurrence(title: event.title ?? "Без названия", date: date, metadata: metadata))
                if date >= tomorrow { upcomingIDs.insert(metadata.id) }
            }
            if let widgetLimit, upcomingIDs.count >= widgetLimit { break }
            cursor = next
        }
        return rows
    }
}
