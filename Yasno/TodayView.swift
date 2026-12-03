import EventKit
import SwiftUI
import UIKit

@MainActor
struct TodayView: View {
    @StateObject private var model = CalendarModel()
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                Section("События на сегодня") {
                    switch model.status {
                    case .fullAccess:
                        if model.events.isEmpty {
                            Text("На сегодня событий нет").foregroundStyle(.secondary)
                        } else {
                            ForEach(model.events.indices, id: \.self) { index in
                                let event = model.events[index]
                                HStack(spacing: 12) {
                                    Circle().fill(CalendarStyle.color(event.colorHex))
                                        .frame(width: 9, height: 9)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(event.title)
                                        Text(event.allDay ? "Весь день" : CalendarStyle.time(event.start))
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    case .notDetermined:
                        Text("Разрешите чтение календаря, чтобы видеть свои события здесь и в виджете.")
                        Button("Разрешить доступ к календарю") {
                            Task { await model.requestAccess() }
                        }
                        .disabled(model.requesting)
                    default:
                        Text("Ясно не может читать события. Проверьте полный доступ к календарям в настройках iPhone.")
                        Button("Открыть настройки") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                }

                Section("Диагностика") {
                    LabeledContent("Доступ к календарю", value: model.accessDescription)
                    LabeledContent("Общая папка", value: model.hasContainer ? "Доступна" : "Недоступна")
                    LabeledContent("Последняя запись", value: model.writtenAt.map {
                        $0.formatted(date: .numeric, time: .standard)
                    } ?? "Нет снимка")
                    if let issue = model.issue {
                        Text(issue).font(.footnote)
                    }
                }
            }
            .navigationTitle("Ясно")
        }
        .onChange(of: phase, initial: true) { _, newPhase in
            if newPhase == .active { model.refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged, object: model.store)) { _ in
            if phase == .active { model.refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            if phase == .active { model.refresh() }
        }
    }
}
