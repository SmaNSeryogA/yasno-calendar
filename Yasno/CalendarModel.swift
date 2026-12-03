import EventKit
import SwiftUI
import WidgetKit

@MainActor
final class CalendarModel: ObservableObject {
    let store = EKEventStore()
    @Published private(set) var status = EKEventStore.authorizationStatus(for: .event)
    @Published private(set) var events: [TodayEvent] = []
    @Published private(set) var hasContainer = false
    @Published private(set) var writtenAt: Date?
    @Published private(set) var issue: String?
    @Published private(set) var requesting = false

    var accessDescription: String {
        switch status {
        case .fullAccess: return "Полный доступ"
        case .writeOnly: return "Только запись"
        case .restricted: return "Ограничен системой"
        case .denied: return "Запрещён"
        case .notDetermined: return "Ещё не запрошен"
        @unknown default: return "Неизвестен"
        }
    }

    func requestAccess() async {
        guard !requesting else { return }
        requesting = true
        defer { requesting = false }
        do {
            _ = try await store.requestFullAccessToEvents()
            refresh()
        } catch {
            refresh()
            issue = "Запрос доступа к календарю не удался."
        }
    }

    func refresh() {
        status = EKEventStore.authorizationStatus(for: .event)
        let url = SnapshotFile.url
        hasContainer = url != nil
        issue = nil
        guard status == .fullAccess else {
            events = []
            writtenAt = nil
            if let url {
                do {
                    try SnapshotFile.remove(at: url)
                } catch {
                    issue = "Не удалось удалить прежний снимок."
                }
            }
            WidgetCenter.shared.reloadAllTimelines()
            return
        }

        let snapshot = CalendarSource.snapshot(from: store, at: Date())
        events = snapshot.events
        guard let url else {
            writtenAt = nil
            WidgetCenter.shared.reloadAllTimelines()
            return
        }
        do {
            try snapshot.encoded().write(to: url, options: .atomic)
            writtenAt = snapshot.writtenAt
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            writtenAt = (try? SnapshotFile.read(at: url))?.writtenAt
            issue = "Не удалось записать снимок в общую папку."
        }
    }
}
