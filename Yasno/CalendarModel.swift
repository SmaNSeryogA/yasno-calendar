import EventKit
import OSLog
import SwiftUI
import WidgetKit

@MainActor
final class CalendarModel: ObservableObject {
    let store = EKEventStore()
    private let logger = Logger(subsystem: "ru.yasno.calendar", category: "Calendar")
    @Published private(set) var status = EKEventStore.authorizationStatus(for: .event)
    @Published private(set) var events: [TodayEvent] = []
    @Published private(set) var hasContainer = false
    @Published private(set) var writtenAt: Date?
    @Published private(set) var issue: String?
    @Published private(set) var requesting = false

    func requestAccess(hideDuplicateHolidays: Bool = false) async {
        guard !requesting else { return }
        requesting = true
        defer { requesting = false }
        do {
            _ = try await store.requestFullAccessToEvents()
            refresh(hideDuplicateHolidays: hideDuplicateHolidays)
        } catch {
            refresh(hideDuplicateHolidays: hideDuplicateHolidays)
            logger.error("Could not request calendar access: \((error as NSError).code, privacy: .public)")
            issue = "Запрос доступа к календарю не удался."
        }
    }

    func refresh(hideDuplicateHolidays: Bool = false) {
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
                    logger.error("Could not remove calendar snapshot: \((error as NSError).code, privacy: .public)")
                    issue = "Не удалось удалить прежний снимок."
                }
            }
            WidgetCenter.shared.reloadAllTimelines()
            return
        }

        let snapshot = CalendarSource.snapshot(from: store, at: Date(), hideDuplicateHolidays: hideDuplicateHolidays)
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
            logger.error("Could not write calendar snapshot: \((error as NSError).code, privacy: .public)")
            writtenAt = (try? SnapshotFile.read(at: url))?.writtenAt
            issue = "Не удалось записать снимок в общую папку."
        }
    }
}
