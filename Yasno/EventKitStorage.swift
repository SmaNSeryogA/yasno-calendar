import EventKit
import Foundation

final class EventKitStorage: CalendarStorage {
    let store = EKEventStore()

    private func calendarInfo(_ calendar: EKCalendar) -> EventCalendar {
        EventCalendar(id: calendar.calendarIdentifier, title: calendar.title,
                      colorHex: CalendarSource.hexColor(calendar.cgColor), writable: calendar.allowsContentModifications)
    }

    var calendars: [EventCalendar] {
        store.calendars(for: .event).map(calendarInfo).sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    func events(in interval: DateInterval) -> [CalendarEvent] {
        events(in: interval, calendar: .current, hideDuplicateHolidays: false)
    }

    func events(in interval: DateInterval, calendar: Calendar, hideDuplicateHolidays: Bool) -> [CalendarEvent] {
        let matches = CalendarSource.matchingEvents(from: store, in: interval, calendar: calendar,
                                                   hideDuplicateHolidays: hideDuplicateHolidays)
        return matches.map(record).sorted {
            if $0.draft.allDay != $1.draft.allDay { return $0.draft.allDay }
            if $0.draft.start != $1.draft.start { return $0.draft.start < $1.draft.start }
            return $0.id.item < $1.id.item
        }
    }

    private func record(_ event: EKEvent) -> CalendarEvent {
        let calendar = calendarInfo(event.calendar)
        let id = OccurrenceID(item: event.calendarItemIdentifier, start: event.occurrenceDate ?? event.startDate, calendar: calendar.id)
        let alarms = event.alarms ?? []
        let relative = alarms.filter { $0.absoluteDate == nil && $0.structuredLocation == nil }.map(\.relativeOffset).sorted()
        let draft = EventDraft(title: event.title ?? "", start: event.startDate, end: event.endDate,
                               allDay: event.isAllDay, repetition: repetition(event.recurrenceRules ?? []),
                               alarms: relative, otherAlarms: relative.count != alarms.count,
                               location: event.location ?? "", notes: event.notes ?? "",
                               link: event.url?.absoluteString ?? "", calendarID: calendar.id)
        return CalendarEvent(id: id, draft: draft, calendar: calendar,
                             modified: event.lastModifiedDate, recurring: event.hasRecurrenceRules || event.isDetached)
    }

    private func repetition(_ rules: [EKRecurrenceRule]) -> EventRepeat {
        guard let rule = rules.first else { return .none }
        guard rules.count == 1, rule.interval == 1, rule.recurrenceEnd == nil,
              (rule.daysOfTheWeek ?? []).isEmpty, (rule.daysOfTheMonth ?? []).isEmpty,
              (rule.monthsOfTheYear ?? []).isEmpty, (rule.weeksOfTheYear ?? []).isEmpty,
              (rule.daysOfTheYear ?? []).isEmpty, (rule.setPositions ?? []).isEmpty else { return .custom }
        switch rule.frequency {
        case .daily: return .daily
        case .weekly: return .weekly
        case .monthly: return .monthly
        case .yearly: return .yearly
        @unknown default: return .custom
        }
    }

    private func occurrence(_ original: CalendarEvent) throws -> EKEvent {
        let id = original.id
        guard let calendar = store.calendar(withIdentifier: id.calendar) else { throw CalendarFailure.changed }
        let predicate = store.predicateForEvents(withStart: original.draft.start.addingTimeInterval(-1),
                                                 end: original.draft.start.addingTimeInterval(1), calendars: [calendar])
        guard let event = store.events(matching: predicate).first(where: {
            $0.calendarItemIdentifier == id.item && ($0.occurrenceDate ?? $0.startDate) == id.start
        }), record(event) == original else { throw CalendarFailure.changed }
        return event
    }

    func save(_ draft: EventDraft, original: CalendarEvent?, span: EKSpan) throws {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { throw CalendarFailure.access }
        guard let calendar = store.calendar(withIdentifier: draft.calendarID), calendar.allowsContentModifications
        else { throw CalendarFailure.calendar }
        let event = try original.map { try occurrence($0) } ?? EKEvent(eventStore: store)
        let old = original?.draft
        if old?.calendarID != draft.calendarID { event.calendar = calendar }
        if old?.title != draft.title { event.title = draft.title }
        if old?.allDay != draft.allDay { event.isAllDay = draft.allDay }
        if old?.start != draft.start || old?.allDay != draft.allDay { event.startDate = draft.start }
        if old?.end != draft.end || old?.allDay != draft.allDay || old?.start != draft.start { event.endDate = draft.end }
        if old?.location != draft.location { event.location = draft.location }
        if old?.notes != draft.notes { event.notes = draft.notes }
        if old?.link != draft.link { event.url = draft.link.isEmpty ? nil : URL(string: draft.link) }
        if old?.repetition != draft.repetition {
            let frequency: EKRecurrenceFrequency?
            switch draft.repetition {
            case .daily: frequency = .daily
            case .weekly: frequency = .weekly
            case .monthly: frequency = .monthly
            case .yearly: frequency = .yearly
            case .none, .custom: frequency = nil
            }
            event.recurrenceRules = frequency.map { [EKRecurrenceRule(recurrenceWith: $0, interval: 1, end: nil)] }
        }
        if old?.alarms != draft.alarms || old?.otherAlarms != draft.otherAlarms {
            event.alarms = draft.alarms.map { EKAlarm(relativeOffset: $0) }
        }
        do {
            try store.save(event, span: span)
        } catch {
            store.reset()
            throw error
        }
    }

    func remove(_ event: CalendarEvent, span: EKSpan) throws {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { throw CalendarFailure.access }
        let occurrence = try self.occurrence(event)
        do {
            try store.remove(occurrence, span: span)
        } catch {
            store.reset()
            throw error
        }
    }
}
