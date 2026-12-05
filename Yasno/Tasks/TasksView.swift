import EventKit
import SwiftUI

@MainActor
struct TasksView: View {
    @State private var store = EKEventStore()
    @State private var status = EKEventStore.authorizationStatus(for: .reminder)
    @State private var groups: [ReminderSection: [DatedReminder]] = [:]
    @State private var lists: [EKCalendar] = []
    @State private var revision = 0
    @State private var loaded = false
    @State private var presenting = false
    @State private var issue: String?

    var body: some View {
        List {
            if status != .fullAccess {
                TaskAccessView(entity: .reminder, status: status) { revision += 1 }
            } else {
                if let issue {
                    Section {
                        Text(issue)
                        Button("Обновить") { revision += 1 }
                    }
                }
                if groups.isEmpty && issue == nil {
                    if loaded {
                        ContentUnavailableView("Задач со сроком пока нет", systemImage: "checklist")
                    } else {
                        ProgressView("Загружаем задачи")
                    }
                }
                ForEach(ReminderSection.allCases, id: \.self) { section in
                    if let reminders = groups[section] {
                        Section(section.rawValue) {
                            ForEach(reminders) { reminder in
                                HStack(spacing: 8) {
                                    Button {
                                        complete(reminder)
                                    } label: {
                                        Image(systemName: "circle")
                                            .frame(width: 44, height: 44)
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(!reminder.writable)
                                    .accessibilityLabel("Выполнить задачу «\(reminder.title)»")
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(reminder.title)
                                        Text(reminder.due.formatted(Date.FormatStyle(date: .abbreviated,
                                                  time: reminder.hasTime ? .shortened : .omitted, locale: CalendarStyle.russian)))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(reminder.list).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Задачи")
        .toolbar {
            if status == .fullAccess {
                ToolbarItem(placement: .primaryAction) {
                    Button { presenting = true } label: { Label("Новая задача", systemImage: "plus") }
                }
            }
        }
        .sheet(isPresented: $presenting) {
            ReminderForm(store: store, lists: lists) { revision += 1 }
        }
        .refreshTaskData(trigger: revision) { await refresh() }
    }

    private func refresh() async {
        status = EKEventStore.authorizationStatus(for: .reminder)
        guard status == .fullAccess else {
            groups = [:]
            lists = []
            loaded = false
            issue = nil
            return
        }
        lists = store.calendars(for: .reminder).filter(\.allowsContentModifications)
        do {
            let rows = try await ReminderStore.load(from: store)
            guard !Task.isCancelled else { return }
            groups = DatedReminder.grouped(rows, at: Date())
            issue = nil
            loaded = true
        } catch {
            guard !Task.isCancelled else { return }
            issue = error.localizedDescription
        }
    }

    private func complete(_ reminder: DatedReminder) {
        do {
            try ReminderStore.complete(id: reminder.id, due: reminder.due)
            revision += 1
        } catch {
            issue = error.localizedDescription
        }
    }
}

private struct ReminderForm: View {
    let store: EKEventStore
    let lists: [EKCalendar]
    let didSave: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var due = Date()
    @State private var listID = ""
    @State private var issue: String?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Название задачи", text: $title)
                DatePicker("Срок", selection: $due)
                if lists.isEmpty {
                    Text("Создайте список в «Напоминаниях» или включите напоминания в настройках iCloud.")
                } else {
                    Picker("Список", selection: $listID) {
                        ForEach(lists, id: \.calendarIdentifier) { list in
                            Text(list.title).tag(list.calendarIdentifier)
                        }
                    }
                }
                if let issue { Text(issue).foregroundStyle(.red) }
            }
            .navigationTitle("Новая задача")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || lists.isEmpty)
                }
            }
            .onChange(of: lists.map(\.calendarIdentifier), initial: true) { _, ids in
                guard !ids.contains(listID) else { return }
                let preferred = store.defaultCalendarForNewReminders()?.calendarIdentifier
                listID = ids.first(where: { $0 == preferred }) ?? ids.first ?? ""
            }
        }
        .environment(\.locale, CalendarStyle.russian)
    }

    private func save() {
        do {
            try ReminderStore.save(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                   due: due, listID: listID, in: store)
            didSave()
            dismiss()
        } catch {
            issue = error.localizedDescription
        }
    }
}
