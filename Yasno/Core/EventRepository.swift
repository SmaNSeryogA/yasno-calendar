import EventKit
import Foundation

enum EventRepeat: String, CaseIterable {
    case none = "Нет"
    case daily = "Ежедневно"
    case weekly = "Еженедельно"
    case monthly = "Ежемесячно"
    case yearly = "Ежегодно"
    case custom = "По правилу календаря"
}

enum SeriesScope {
    case occurrence, future

    var span: EKSpan { self == .future ? .futureEvents : .thisEvent }
}

struct EventCalendar: Identifiable, Equatable {
    let id: String
    let title: String
    let colorHex: String
    let writable: Bool
}

struct OccurrenceID: Hashable {
    let item: String
    let start: Date
    let calendar: String
}

struct EventDraft: Equatable {
    var title = ""
    var start: Date
    var end: Date // Для события на весь день это полночь после последнего дня.
    var allDay = false
    var repetition = EventRepeat.none
    var alarms: [TimeInterval] = []
    var otherAlarms = false
    var location = ""
    var notes = ""
    var link = ""
    var calendarID: String
}

struct CalendarEvent: Identifiable, Equatable {
    let id: OccurrenceID
    let draft: EventDraft
    let calendar: EventCalendar
    let modified: Date?
    let recurring: Bool

    var title: String { draft.title.isEmpty ? "Без названия" : draft.title }
    func overlaps(_ range: DateInterval) -> Bool {
        draft.start < range.end && (draft.end > range.start || draft.start >= range.start)
    }
}

enum CalendarFailure: LocalizedError {
    case title, dates, calendar, link, alarms, changed, access

    var errorDescription: String? {
        switch self {
        case .title: return "Введите название события."
        case .dates: return "Конец события должен быть позже начала."
        case .calendar: return "Выберите календарь, в который можно записывать события."
        case .link: return "Введите полную ссылку со схемой, например https."
        case .alarms: return "Выберите не больше двух разных напоминаний."
        case .changed: return "Событие изменилось или было удалено. Откройте его заново."
        case .access: return "Для работы с событиями нужен полный доступ к календарям."
        }
    }
}

protocol CalendarStorage {
    var calendars: [EventCalendar] { get }
    func events(in interval: DateInterval) -> [CalendarEvent]
    func save(_ draft: EventDraft, original: CalendarEvent?, span: EKSpan) throws
    func remove(_ event: CalendarEvent, span: EKSpan) throws
}

struct EventRepository {
    let storage: CalendarStorage

    func save(_ input: EventDraft, original: CalendarEvent?, scope: SeriesScope) throws {
        var draft = input
        draft.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !draft.title.isEmpty else { throw CalendarFailure.title }
        guard draft.end > draft.start else { throw CalendarFailure.dates }
        guard storage.calendars.contains(where: { $0.id == draft.calendarID && $0.writable }),
              original?.calendar.writable != false else { throw CalendarFailure.calendar }
        draft.link = draft.link.trimmingCharacters(in: .whitespacesAndNewlines)
        if !draft.link.isEmpty, URL(string: draft.link)?.scheme == nil { throw CalendarFailure.link }
        if original?.draft.alarms != draft.alarms || original?.draft.otherAlarms != draft.otherAlarms {
            guard draft.alarms.count <= 2, Set(draft.alarms).count == draft.alarms.count else {
                throw CalendarFailure.alarms
            }
        }
        try storage.save(draft, original: original, span: scope.span)
    }

    func remove(_ event: CalendarEvent, scope: SeriesScope) throws {
        guard event.calendar.writable else { throw CalendarFailure.calendar }
        try storage.remove(event, span: scope.span)
    }
}

struct EventFormState {
    var draft: EventDraft
    let original: CalendarEvent?
    var issue: String?
    private(set) var saved = false

    init(draft: EventDraft, original: CalendarEvent?) {
        self.draft = draft
        self.original = original
    }

    mutating func submit(to repository: EventRepository, scope: SeriesScope, hasAccess: Bool) -> Bool {
        guard !saved else { return false }
        do {
            guard hasAccess else { throw CalendarFailure.access }
            try repository.save(draft, original: original, scope: scope)
            saved = true
            issue = nil
            return true
        } catch {
            CalendarLog.error("Сохранение события", error)
            issue = (error as? CalendarFailure)?.errorDescription ??
                "Календарь не сохранил изменения. Проверьте доступ к календарю и попробуйте ещё раз."
            return false
        }
    }
}
