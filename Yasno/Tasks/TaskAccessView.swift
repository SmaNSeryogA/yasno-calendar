import EventKit
import OSLog
import SwiftUI
import UIKit
import WidgetKit

// Оба экрана запрашивают свой тип доступа, только когда человек нажимает кнопку.
struct TaskAccessView: View {
    let entity: EKEntityType
    let status: EKAuthorizationStatus
    let didChange: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var requesting = false
    @State private var issue: String?

    private var message: String {
        entity == .reminder
            ? "Для задач нужен полный доступ к напоминаниям iPhone."
            : "Для отсчётов нужен полный доступ к календарям iPhone."
    }

    var body: some View {
        Section {
            Text(message)
            if let issue { Text(issue).foregroundStyle(.secondary) }
            if status == .notDetermined || (entity == .event && status == .writeOnly) {
                Button("Разрешить доступ") {
                    Task { await request() }
                }
                .disabled(requesting)
            }
            if status != .notDetermined {
                Button("Открыть настройки") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        }
    }

    @MainActor private func request() async {
        guard !requesting else { return }
        requesting = true
        defer { requesting = false }
        let store = EKEventStore()
        do {
            if entity == .reminder {
                _ = try await store.requestFullAccessToReminders()
            } else {
                _ = try await store.requestFullAccessToEvents()
            }
            issue = nil
        } catch {
            Logger(subsystem: "ru.yasno.calendar", category: "Access").error("Ошибка запроса доступа: \((error as NSError).code)")
            issue = "Не удалось запросить доступ. Попробуйте ещё раз."
        }
        WidgetCenter.shared.reloadAllTimelines()
        didChange()
    }
}

// SwiftUI отменяет предыдущую загрузку при изменении базы или календарного дня.
private struct TaskDataRefresh: ViewModifier {
    @Environment(\.scenePhase) private var phase
    @State private var revision = 0
    let trigger: Int
    let refresh: () async -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: trigger) { _, _ in revision += 1 }
            .onChange(of: phase) { _, next in
                if next == .active { revision += 1 }
            }
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
                if phase == .active { revision += 1 }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                revision += 1
            }
            .task(id: revision) { await refresh() }
    }
}

extension View {
    func refreshTaskData(trigger: Int, _ action: @escaping () async -> Void) -> some View {
        modifier(TaskDataRefresh(trigger: trigger, refresh: action))
    }
}
