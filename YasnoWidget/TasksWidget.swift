import AppIntents
import EventKit
import SwiftUI
import WidgetKit

struct TasksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ReminderStore.widgetKind, provider: TasksProvider()) { entry in
            TasksWidgetContent(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Задачи")
        .description("Задачи на сегодня. Нажмите на кружок, чтобы отметить выполнение.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct TasksEntry: TimelineEntry {
    let date: Date
    let rows: [DatedReminder]
    var message: String? = nil
}

private struct TasksProvider: TimelineProvider {
    func placeholder(in context: Context) -> TasksEntry {
        let now = Date()
        return TasksEntry(date: now, rows: [DatedReminder(id: "preview", title: "Оплатить интернет",
                         list: "Дом", due: now, hasTime: false, writable: false)])
    }

    func getSnapshot(in context: Context, completion: @escaping (TasksEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { completion(await entries()[0]) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TasksEntry>) -> Void) {
        Task {
            let rows = await entries()
            completion(Timeline(entries: rows, policy: .after(min(rows[1].date, rows[0].date.addingTimeInterval(900)))))
        }
    }

    private func entries() async -> [TasksEntry] {
        let now = Date()
        let calendar = Calendar.current
        let tomorrow = calendar.dateInterval(of: .day, for: now)!.end
        let dates = [now, tomorrow]
        do {
            let end = calendar.date(byAdding: .day, value: 1, to: tomorrow)!
            let interval = DateInterval(start: calendar.startOfDay(for: now), end: end)
            let reminders = try await ReminderStore.load(from: EKEventStore(), calendar: calendar, during: interval)
            return dates.map { date in
                let today = DatedReminder.grouped(reminders, at: date, calendar: calendar)[.today] ?? []
                return TasksEntry(date: date, rows: Array(today.prefix(3)))
            }
        } catch {
            let message = EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
                ? "Не удалось загрузить задачи." : "Откройте «Задачи» в Ясно и разрешите доступ к напоминаниям."
            return dates.map { TasksEntry(date: $0, rows: [], message: message) }
        }
    }
}

private struct TasksWidgetContent: View {
    let entry: TasksEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Задачи на сегодня").font(.headline)
            if let message = entry.message {
                Text(message).font(.caption)
            } else if entry.rows.isEmpty {
                Text("На сегодня задач нет").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ViewThatFits(in: .vertical) {
                    rows(limit: family == .systemMedium ? 3 : 2)
                    rows(limit: 2)
                    rows(limit: 1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func rows(limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(entry.rows.prefix(limit)) { row in
                Button(intent: CompleteReminderIntent(reminderID: row.id, due: row.due)) {
                    HStack(spacing: 7) {
                        Image(systemName: "circle")
                        Text(row.title).font(.subheadline).lineLimit(1)
                        Spacer(minLength: 0)
                        if family == .systemMedium {
                            Text(row.hasTime ? CalendarStyle.time(row.due) : row.list)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!row.writable)
                .accessibilityLabel("Выполнить задачу «\(row.title)»")
                .privacySensitive()
            }
        }
    }
}
