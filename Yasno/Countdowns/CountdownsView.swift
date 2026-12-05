import EventKit
import SwiftUI

@MainActor
struct CountdownsView: View {
    @EnvironmentObject private var settings: ThemeStore
    @State private var status = EKEventStore.authorizationStatus(for: .event)
    @State private var cards: [CountdownOccurrence] = []
    @State private var asOf = Date()
    @State private var archive = false
    @State private var presenting = false
    @State private var loaded = false
    @State private var revision = 0
    @State private var issue: String?

    var body: some View {
        List {
            if status != .fullAccess {
                TaskAccessView(entity: .event, status: status) { revision += 1 }
            } else {
                Picker("Даты", selection: $archive) {
                    Text("Предстоящие").tag(false)
                    Text("Архив").tag(true)
                }
                .pickerStyle(.segmented)
                if let issue {
                    Text(issue)
                    Button("Обновить") { revision += 1 }
                } else if !loaded {
                    ProgressView("Загружаем даты")
                } else if cards.isEmpty {
                    ContentUnavailableView(archive ? "В архиве пока пусто" : "Предстоящих дат пока нет",
                                           systemImage: "calendar")
                } else {
                    ForEach(cards) { card in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(card.metadata.emoji)  \(archive ? card.title : card.heading)")
                                .font(.headline)
                            if !archive {
                                Text(card.label(at: asOf)).font(.largeTitle.bold()).monospacedDigit()
                            }
                            Text(card.date.formatted(.dateTime.locale(CalendarStyle.russian).day().month(.wide).year()))
                                .font(.subheadline)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(CalendarStyle.color(card.metadata.color.rawValue).opacity(0.20),
                                    in: RoundedRectangle(cornerRadius: 18))
                        .accessibilityElement(children: .combine)
                        .listRowSeparator(.hidden)
                    }
                }
            }
        }
        .navigationTitle("Отсчёты")
        .toolbar {
            if status == .fullAccess {
                ToolbarItem(placement: .primaryAction) {
                    Button { presenting = true } label: { Label("Новый отсчёт", systemImage: "plus") }
                }
            }
        }
        .sheet(isPresented: $presenting) {
            CountdownForm { revision += 1 }
        }
        .onChange(of: status) { _, _ in settings.refreshDigests() }
        .onChange(of: archive) { _, _ in
            loaded = false
            revision += 1
        }
        .refreshTaskData(trigger: revision) { await refresh() }
    }

    private func refresh() async {
        status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess else {
            cards = []
            loaded = false
            issue = nil
            return
        }
        do {
            let now = Date()
            let showArchive = archive
            let occurrences = try await CountdownStore.shared.occurrences(at: now, includePast: showArchive)
            guard !Task.isCancelled, showArchive == archive else { return }
            let result = CountdownOccurrence.cards(from: occurrences, at: now)
            cards = showArchive ? result.archive : result.upcoming
            asOf = now
            loaded = true
            issue = nil
        } catch {
            guard !Task.isCancelled else { return }
            issue = error.localizedDescription
        }
    }
}

private struct CountdownForm: View {
    let didSave: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var date = Date()
    @State private var emoji = "📅"
    @State private var color = CountdownTint.sage
    @State private var yearly = false
    @State private var reminder = false
    @State private var alarmDays = 1
    @State private var saving = false
    @State private var issue: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название, например «Отпуск»", text: $title)
                    DatePicker("Дата", selection: $date, in: CountdownStore.dateRange, displayedComponents: .date)
                    Toggle("Повторять каждый год", isOn: $yearly)
                }
                Section {
                    Picker("Эмодзи", selection: $emoji) {
                        ForEach(["📅", "🌴", "🎂", "🎓", "💍", "✈️", "🎉"], id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Цвет", selection: $color) {
                        ForEach(CountdownTint.allCases, id: \.self) { tint in
                            Text(tint.name).tag(tint)
                        }
                    }
                }
                Section {
                    Toggle("Напомнить заранее", isOn: $reminder)
                    if reminder {
                        Stepper("Дней до события: \(alarmDays)", value: $alarmDays, in: 0...365)
                    }
                }
                if let issue { Text(issue).foregroundStyle(.red) }
            }
            .disabled(saving)
            .navigationTitle("Новый отсчёт")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { Task { await save() } }
                        .disabled(saving || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .environment(\.locale, CalendarStyle.russian)
        .interactiveDismissDisabled(saving)
    }

    @MainActor private func save() async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        do {
            try await CountdownStore.shared.save(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                                 date: date, metadata: CountdownMetadata(id: UUID(), emoji: emoji, color: color),
                                                 yearly: yearly, alarmDays: reminder ? alarmDays : nil)
            didSave()
            dismiss()
        } catch {
            issue = error.localizedDescription
        }
    }
}
