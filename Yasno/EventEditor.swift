import SwiftUI

private func alarmLabel(_ offset: TimeInterval) -> String {
    if offset == 0 { return "В момент начала" }
    let minutes = Int(abs(offset) / 60)
    let amount = minutes > 0 && minutes.isMultiple(of: 1440) ? "\(minutes / 1440) дн." :
        (minutes > 0 && minutes.isMultiple(of: 60) ? "\(minutes / 60) ч." : "\(minutes) мин.")
    return offset < 0 ? "За " + amount : "Через " + amount
}

struct EventEditor: View {
    @Environment(\.yasnoColors) private var colors
    @ObservedObject var model: CalendarModel
    @State private var form: EventFormState
    let didSave: () -> Void
    @FocusState private var titleFocused: Bool
    @State private var choosingScope = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    private var layout: CalendarLayout { CalendarLayout(calendar: calendar) }
    private let offsets: [TimeInterval] = [0, -300, -900, -1800, -3600, -7200, -86400, -172800, -604800]

    init(model: CalendarModel, draft: EventDraft, original: CalendarEvent?, didSave: @escaping () -> Void) {
        self.model = model
        _form = State(initialValue: EventFormState(draft: draft, original: original))
        self.didSave = didSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название", text: $form.draft.title, axis: .vertical).focused($titleFocused).accessibilityIdentifier("event-title")
                    Toggle("Весь день", isOn: Binding(get: { form.draft.allDay }, set: setAllDay))
                    DatePicker("Начало", selection: Binding(get: { form.draft.start }, set: setStart),
                               displayedComponents: form.draft.allDay ? [.date] : [.date, .hourAndMinute])
                    DatePicker("Конец", selection: endSelection, in: form.draft.start...,
                               displayedComponents: form.draft.allDay ? [.date] : [.date, .hourAndMinute])
                }
                .listRowBackground(colors.surface.color)
                Section {
                    Picker("Календарь", selection: $form.draft.calendarID) {
                        ForEach(model.calendars.filter(\.writable)) { calendar in
                            Text(calendar.title).tag(calendar.id)
                        }
                    }
                    if model.calendars.allSatisfy({ !$0.writable }) {
                        Text("Добавьте календарь с правом записи в приложении «Календарь».").font(.footnote)
                    }
                    Picker("Повтор", selection: $form.draft.repetition) {
                        ForEach(EventRepeat.allCases.filter { $0 != .custom || form.original?.draft.repetition == .custom }, id: \.self) {
                            Text($0.rawValue).tag($0)
                        }
                    }
                }
                .listRowBackground(colors.surface.color)
                Section("Напоминания") { reminders }
                    .listRowBackground(colors.surface.color)
                Section {
                    TextField("Место", text: $form.draft.location)
                    TextField("Ссылка", text: $form.draft.link)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Заметка", text: $form.draft.notes, axis: .vertical).lineLimit(2...8)
                }
                .listRowBackground(colors.surface.color)
            }
            .scrollContentBackground(.hidden)
            .background(colors.background.color)
            .foregroundStyle(colors.text.color)
            .navigationTitle(form.original == nil ? "Новое событие" : "Правка события")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        if form.original?.recurring == true { choosingScope = true } else { save(.occurrence) }
                    }
                    .disabled(form.saved)
                    .accessibilityIdentifier("event-save")
                    .confirmationDialog("Какие события изменить?", isPresented: $choosingScope, titleVisibility: .visible) {
                        Button("Только это") { save(.occurrence) }
                        Button("Это и будущие") { save(.future) }
                        Button("Отмена", role: .cancel) {}
                    }
                }
            }
            .alert("Не удалось сохранить событие", isPresented: Binding(get: { form.issue != nil }, set: { if !$0 { form.issue = nil } })) {
                Button("Хорошо") { form.issue = nil }
            } message: { Text(form.issue ?? "") }
        }
    }

    @ViewBuilder private var reminders: some View {
        if form.draft.otherAlarms || form.draft.alarms.count > 2 || Set(form.draft.alarms).count != form.draft.alarms.count {
            Text("У события свои напоминания из календаря.")
            Button("Заменить напоминания") {
                form.draft.otherAlarms = false
                form.draft.alarms = []
            }
        } else {
            ForEach(form.draft.alarms, id: \.self) { offset in
                HStack {
                    Text(alarmLabel(offset))
                    Spacer()
                    IconAction(label: "Убрать напоминание", icon: "minus.circle") {
                        form.draft.alarms.removeAll { $0 == offset }
                    }
                }
            }
            if form.draft.alarms.count < 2 {
                Menu("Добавить напоминание") {
                    ForEach(offsets.filter { !form.draft.alarms.contains($0) }, id: \.self) { offset in
                        Button(alarmLabel(offset)) { form.draft.alarms.append(offset) }
                    }
                }.frame(minHeight: 44)
            }
        }
    }

    private var endSelection: Binding<Date> {
        Binding {
            form.draft.allDay ? max(form.draft.start, layout.adding(-1, to: form.draft.end)) : form.draft.end
        } set: { date in
            form.draft.end = form.draft.allDay ? layout.adding(1, to: layout.calendar.startOfDay(for: date)) : date
        }
    }

    private func setStart(_ date: Date) {
        if form.draft.allDay {
            let length = layout.calendar.dateComponents([.day], from: form.draft.start, to: form.draft.end).day ?? 1
            form.draft.start = layout.calendar.startOfDay(for: date)
            form.draft.end = layout.adding(max(1, length), to: form.draft.start)
        } else {
            let duration = max(60, form.draft.end.timeIntervalSince(form.draft.start))
            form.draft.start = date
            form.draft.end = date.addingTimeInterval(duration)
        }
    }

    private func setAllDay(_ allDay: Bool) {
        titleFocused = false
        form.draft.allDay = allDay
        if allDay {
            form.draft.start = layout.calendar.startOfDay(for: form.draft.start)
            let last = max(form.draft.start, form.draft.end.addingTimeInterval(-1))
            form.draft.end = layout.dayInterval(last).end
        } else {
            let last = layout.adding(-1, to: form.draft.end)
            form.draft.start = layout.calendar.date(bySettingHour: 9, minute: 0, second: 0, of: form.draft.start) ?? form.draft.start
            form.draft.end = layout.calendar.date(bySettingHour: 10, minute: 0, second: 0, of: last) ?? form.draft.start.addingTimeInterval(3600)
        }
    }

    private func save(_ scope: SeriesScope) {
        if form.submit(to: model.repository, scope: scope, hasAccess: CalendarAccess(model.status) == .calendar) {
            didSave()
        }
    }
}

struct EventDetails: View {
    @Environment(\.yasnoColors) private var colors
    @ObservedObject var model: CalendarModel
    let event: CalendarEvent
    let complete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var editing: CalendarEvent?
    @State private var confirming = false
    @State private var issue: String?

    private var current: CalendarEvent? {
        model.byDay.values.lazy.compactMap { $0.first(where: { $0.id == event.id }) }.first
    }

    var body: some View {
        NavigationStack {
            Group {
                if let item = current {
                    List {
                        Section {
                            Text(item.title).font(.title2.bold())
                            let draft = item.draft
                            if draft.allDay { Text("Весь день") }
                            LabeledContent("Начало", value: formatted(draft.start, allDay: draft.allDay))
                            LabeledContent("Конец", value: formatted(draft.allDay ? draft.end.addingTimeInterval(-1) : draft.end, allDay: draft.allDay))
                            LabeledContent("Календарь", value: item.calendar.title)
                            LabeledContent("Повтор", value: draft.repetition.rawValue)
                            ForEach(draft.alarms.indices, id: \.self) { i in
                                LabeledContent("Напоминание", value: alarmLabel(draft.alarms[i]))
                            }
                            if draft.otherAlarms { Text("Есть дополнительные напоминания календаря") }
                            if !draft.location.isEmpty { LabeledContent("Место", value: draft.location) }
                            if !draft.notes.isEmpty { Text(draft.notes).textSelection(.enabled) }
                            if !draft.link.isEmpty { LabeledContent("Ссылка", value: draft.link).textSelection(.enabled) }
                        }
                        .listRowBackground(colors.surface.color)
                        if item.calendar.writable {
                            Button("Изменить событие") { editing = item }
                                .listRowBackground(colors.surface.color)
                            Button("Удалить событие", role: .destructive) { confirming = true }
                                .listRowBackground(colors.surface.color)
                                .confirmationDialog("Удалить событие?", isPresented: $confirming, titleVisibility: .visible) {
                                    Button(item.recurring ? "Только это" : "Удалить", role: .destructive) { remove(item, scope: .occurrence) }
                                    if item.recurring {
                                        Button("Это и будущие", role: .destructive) { remove(item, scope: .future) }
                                    }
                                    Button("Отмена", role: .cancel) {}
                                }
                        }
                    }
                } else {
                    ContentUnavailableView("Событие больше не доступно", systemImage: "calendar")
                }
            }
            .scrollContentBackground(.hidden)
            .background(colors.background.color)
            .foregroundStyle(colors.text.color)
            .navigationTitle("Событие").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Закрыть") { dismiss() } }
            .sheet(item: $editing) { item in
                EventEditor(model: model, draft: item.draft, original: item) {
                    editing = nil
                    complete()
                }
            }
            .alert("Не удалось удалить событие", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })) {
                Button("Хорошо") { issue = nil }
            } message: { Text(issue ?? "") }
        }
    }

    private func formatted(_ date: Date, allDay: Bool) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: allDay ? .omitted : .shortened, locale: CalendarStyle.russian))
    }

    private func remove(_ item: CalendarEvent, scope: SeriesScope) {
        do {
            try model.repository.remove(item, scope: scope)
            complete()
        } catch {
            CalendarLog.error("Удаление события", error)
            issue = (error as? CalendarFailure)?.errorDescription ?? "Календарь не удалил событие. Попробуйте ещё раз."
        }
    }
}
