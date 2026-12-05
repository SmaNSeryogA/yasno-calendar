import EventKit
import SwiftUI
import UIKit

@MainActor
struct TodayView: View {
    @StateObject private var model = CalendarModel()
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @Environment(\.yasnoColors) private var colors
    @EnvironmentObject private var settings: ThemeStore

    var body: some View {
        NavigationStack {
            List {
                Section("События на сегодня") {
                    switch model.status {
                    case .fullAccess:
                        if model.events.isEmpty {
                            Text("На сегодня событий нет").foregroundStyle(colors.secondaryText.color)
                        } else {
                            ForEach(model.events.indices, id: \.self) { index in
                                let event = model.events[index]
                                HStack(spacing: 12) {
                                    Circle().fill(CalendarStyle.color(event.colorHex))
                                        .frame(width: 9, height: 9)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(event.title)
                                        Text(event.allDay ? "Весь день" : CalendarStyle.time(event.start))
                                            .font(.subheadline).foregroundStyle(colors.secondaryText.color)
                                    }
                                }
                            }
                        }
                    case .notDetermined:
                        Text("Разрешите чтение календаря, чтобы видеть свои события здесь и в виджете.")
                        Button("Разрешить доступ к календарю") {
                            Task { await model.requestAccess(hideDuplicateHolidays: settings.hideDuplicateHolidays) }
                        }
                        .disabled(model.requesting)
                    default:
                        Text("Ясно не может читать события. Проверьте полный доступ к календарям в настройках iPhone.")
                        Button("Открыть настройки") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                }
                .listRowBackground(colors.surface.color)
            }
            .scrollContentBackground(.hidden)
            .background(colors.background.color.ignoresSafeArea())
            .foregroundStyle(colors.text.color)
            .navigationTitle("Ясно")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        YasnoSettingsView {
                            YasnoAboutView(status: model.status, hasContainer: model.hasContainer,
                                           writtenAt: model.writtenAt, issue: model.issue)
                        }
                    } label: {
                        Label("Настройки", systemImage: "gearshape")
                            .labelStyle(.iconOnly)
                    }
                }
            }
        }
        .onChange(of: phase, initial: true) { _, newPhase in
            if newPhase == .active { refresh() }
        }
        .onChange(of: settings.hideDuplicateHolidays) { _, _ in
            if phase == .active { refresh() }
        }
        .onChange(of: model.status) { _, _ in
            settings.refreshDigests()
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged, object: model.store)) { _ in
            if phase == .active { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            if phase == .active { refresh() }
        }
    }

    private func refresh() {
        model.refresh(hideDuplicateHolidays: settings.hideDuplicateHolidays)
    }
}
