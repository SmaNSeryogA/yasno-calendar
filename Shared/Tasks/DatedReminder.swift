import Foundation

enum ReminderSection: String, CaseIterable {
    case today = "Сегодня"
    case overdue = "Просроченные"
    case upcoming = "Скоро"
}

struct DatedReminder: Identifiable {
    let id: String
    let title: String
    let list: String
    let due: Date
    let hasTime: Bool
    let writable: Bool

    static func dueDate(_ components: DateComponents, in calendar: Calendar) -> Date? {
        guard components.year != nil, components.month != nil, components.day != nil else { return nil }
        var source = components.calendar ?? Calendar(identifier: .gregorian)
        // Срок без времени привязан к числу на календаре даже после переезда.
        source.timeZone = components.hour == nil ? calendar.timeZone : components.timeZone ?? calendar.timeZone
        var fields = components
        fields.calendar = source
        fields.timeZone = source.timeZone
        return source.date(from: fields)
    }

    static func grouped(_ reminders: [Self], at now: Date, calendar: Calendar = .current) -> [ReminderSection: [Self]] {
        let sorted = reminders.sorted {
            if $0.due != $1.due { return $0.due < $1.due }
            if $0.title != $1.title { return $0.title < $1.title }
            return $0.id < $1.id
        }
        return Dictionary(grouping: sorted) { reminder in
            switch calendar.compare(reminder.due, to: now, toGranularity: .day) {
            case .orderedAscending: return .overdue
            case .orderedDescending: return .upcoming
            case .orderedSame: return .today
            }
        }
    }
}
