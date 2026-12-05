import EventKit
import OSLog
import WidgetKit

enum TaskDataError: String, LocalizedError {
    case remindersAccess = "Разрешите полный доступ к напоминаниям в настройках iPhone."
    case calendarAccess = "Разрешите полный доступ к календарям в настройках iPhone."
    case readReminders = "Не удалось загрузить задачи. Попробуйте ещё раз."
    case listUnavailable = "Список недоступен для записи. Выберите другой список."
    case reminderUnavailable = "Задача больше недоступна. Обновите список."
    case saveReminder = "Не удалось сохранить задачу в «Напоминаниях». Попробуйте ещё раз."
    case completeReminder = "Не удалось отметить задачу. Попробуйте ещё раз."
    case createCalendar = "Не удалось открыть календарь для записи. Проверьте, включены ли календари iCloud или локальный календарь."
    case saveCountdown = "Не удалось сохранить дату в календаре. Проверьте доступ и попробуйте ещё раз."

    var errorDescription: String? { rawValue }

    func logged(_ error: Error? = nil) -> Self {
        // Ни название задачи, ни данные учётной записи в журнал не попадают.
        let code = error.map { ($0 as NSError).code } ?? 0
        Logger(subsystem: "ru.yasno.calendar", category: "Tasks").error("\(self.rawValue, privacy: .public) Код: \(code)")
        return self
    }
}

enum ReminderStore {
    static let widgetKind = "YasnoTasks"

    static func load(from store: EKEventStore, calendar: Calendar = .current, during interval: DateInterval? = nil) async throws -> [DatedReminder] {
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else {
            throw TaskDataError.remindersAccess
        }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: interval?.start, ending: interval?.end, calendars: nil)
        return try await withCheckedThrowingContinuation { continuation in
            _ = store.fetchReminders(matching: predicate) { reminders in
                defer { withExtendedLifetime(store) {} }
                guard let reminders else {
                    continuation.resume(throwing: TaskDataError.readReminders.logged())
                    return
                }
                let rows = reminders.compactMap { reminder -> DatedReminder? in
                    guard !reminder.isCompleted, let fields = reminder.dueDateComponents,
                          let due = DatedReminder.dueDate(fields, in: calendar) else { return nil }
                    return DatedReminder(id: reminder.calendarItemIdentifier, title: reminder.title ?? "Без названия",
                                         list: reminder.calendar.title, due: due, hasTime: fields.hour != nil,
                                         writable: reminder.calendar.allowsContentModifications)
                }
                continuation.resume(returning: rows)
            }
        }
    }

    static func save(title: String, due: Date, listID: String, in store: EKEventStore) throws {
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else {
            throw TaskDataError.remindersAccess.logged()
        }
        guard let list = store.calendar(withIdentifier: listID), list.allowsContentModifications,
              list.allowedEntityTypes.contains(.reminder) else { throw TaskDataError.listUnavailable.logged() }
        let reminder = EKReminder(eventStore: store)
        reminder.calendar = list
        reminder.title = title
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let fields = calendar.dateComponents([.calendar, .timeZone, .year, .month, .day, .hour, .minute], from: due)
        reminder.startDateComponents = fields
        reminder.dueDateComponents = fields
        do {
            try store.save(reminder, commit: true)
        } catch {
            throw TaskDataError.saveReminder.logged(error)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
    }

    static func complete(id: String, due: Date) throws {
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else {
            throw TaskDataError.remindersAccess.logged()
        }
        let store = EKEventStore()
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw TaskDataError.reminderUnavailable.logged()
        }
        // После выполнения повторяющейся задачи iOS может оставить тот же ID
        // следующему сроку. Повторное нажатие на старую строку его не закроет.
        guard !reminder.isCompleted, let fields = reminder.dueDateComponents,
              DatedReminder.dueDate(fields, in: .current) == due else {
            WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
            return
        }
        guard reminder.calendar.allowsContentModifications else { throw TaskDataError.listUnavailable.logged() }
        reminder.isCompleted = true
        do {
            try store.save(reminder, commit: true)
        } catch {
            throw TaskDataError.completeReminder.logged(error)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
    }
}
