import EventKit
import SwiftUI
import WidgetKit

@MainActor
final class CalendarModel: ObservableObject {
    let source = EventKitStorage()
    var repository: EventRepository { EventRepository(storage: source) }

    #if DEBUG && targetEnvironment(simulator)
    private var checkedTestCalendar = false

    private func prepareSimulatorCalendar() throws {
        guard !checkedTestCalendar, status == .fullAccess,
              ProcessInfo.processInfo.environment["YASNO_CALENDAR_UI_TEST"] == "1" else { return }
        checkedTestCalendar = true
        guard source.calendars.allSatisfy({ !$0.writable }) else { return }
        let store = source.store
        guard let local = store.sources.first(where: { $0.sourceType == .local }) else { throw CalendarFailure.calendar }
        let calendar = EKCalendar(for: .event, eventStore: store)
        calendar.source = local
        calendar.title = "Планы"
        try store.saveCalendar(calendar, commit: true)
    }
    #endif

    @Published private(set) var status = EKEventStore.authorizationStatus(for: .event)
    @Published private(set) var byDay: [Date: [CalendarEvent]] = [:]
    @Published private(set) var calendars: [EventCalendar] = []
    @Published private(set) var hasContainer = false
    @Published private(set) var writtenAt: Date?
    @Published private(set) var accessIssue: String?
    @Published private(set) var storageIssue: String?
    var issue: String? { accessIssue ?? storageIssue }
    @Published private(set) var requesting = false

    func requestAccess(days: [Date], calendar: Calendar, hideDuplicateHolidays: Bool) async {
        guard !requesting else { return }
        requesting = true
        defer { requesting = false }
        do {
            _ = try await source.store.requestFullAccessToEvents()
            refresh(days: days, calendar: calendar, hideDuplicateHolidays: hideDuplicateHolidays)
        } catch {
            CalendarLog.error("Запрос доступа", error)
            refresh(days: days, calendar: calendar, hideDuplicateHolidays: hideDuplicateHolidays)
            accessIssue = "Не удалось запросить полный доступ. Проверьте настройки календаря."
        }
    }

    func load(days: [Date], calendar: Calendar, hideDuplicateHolidays: Bool) {
        guard status == .fullAccess, let first = days.first, let last = days.last else {
            byDay = [:]
            return
        }
        let layout = CalendarLayout(calendar: calendar)
        let interval = DateInterval(start: first, end: layout.dayInterval(last).end)
        let events = source.events(in: interval, calendar: calendar, hideDuplicateHolidays: hideDuplicateHolidays)
        byDay = Dictionary(uniqueKeysWithValues: days.map { day in
            let interval = layout.dayInterval(day)
            return (day, events.filter { $0.overlaps(interval) })
        })
    }

    func newDraft(on date: Date, calendar: Calendar) -> EventDraft {
        let start = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date
        let calendarID = source.store.defaultCalendarForNewEvents?.calendarIdentifier
        let writable = calendars.filter(\.writable)
        return EventDraft(start: start, end: start.addingTimeInterval(3600),
                          calendarID: writable.first(where: { $0.id == calendarID })?.id ?? writable.first?.id ?? "")
    }

    func refresh(days: [Date], calendar: Calendar, hideDuplicateHolidays: Bool) {
        status = EKEventStore.authorizationStatus(for: .event)
        accessIssue = nil
        storageIssue = nil
        #if DEBUG && targetEnvironment(simulator)
        do {
            try prepareSimulatorCalendar()
        } catch {
            CalendarLog.error("Создание календаря для UI-теста", error)
            storageIssue = "Не удалось создать календарь на симуляторе."
        }
        #endif
        calendars = status == .fullAccess ? source.calendars : []
        load(days: days, calendar: calendar, hideDuplicateHolidays: hideDuplicateHolidays)
        let url = SnapshotFile.url
        hasContainer = url != nil
        defer { WidgetCenter.shared.reloadAllTimelines() }
        guard let url else {
            writtenAt = nil
            return
        }
        do {
            if status == .fullAccess {
                let snapshot = CalendarSource.snapshot(from: source.store, at: Date(), calendar: calendar,
                                                       hideDuplicateHolidays: hideDuplicateHolidays)
                try snapshot.encoded().write(to: url, options: .atomic)
                writtenAt = snapshot.writtenAt
            } else {
                writtenAt = nil
                try SnapshotFile.remove(at: url)
            }
        } catch {
            CalendarLog.error("Обновление снимка виджета", error)
            writtenAt = nil
            storageIssue = "Не удалось обновить файл виджета."
        }
    }
}
