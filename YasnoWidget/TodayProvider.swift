import EventKit
import WidgetKit

enum TodayContent {
    case snapshot(TodaySnapshot, direct: Bool)
    case openApp
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let content: TodayContent
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: Date(), content: .openApp)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let now = Date()
        completion(TodayEntry(date: now, content: load(at: now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        let midnight = Calendar.current.dateInterval(of: .day, for: now)!.end
        let content = load(at: now)
        var entries = [TodayEntry(date: now, content: content)]
        var refresh = midnight

        if case let .snapshot(snapshot, direct) = content {
            let afterWrite = snapshot.writtenAt.addingTimeInterval(15 * 60)
            if afterWrite > now { refresh = min(refresh, afterWrite) }
            // В режиме EventKit приложение не сообщает виджету об изменениях своей записью.
            if direct { refresh = min(refresh, now.addingTimeInterval(15 * 60)) }
            var cursor = now
            while let end = snapshot.upcoming(at: cursor).map(\.end).filter({ $0 > cursor }).min(), end < midnight {
                entries.append(TodayEntry(date: end, content: content))
                cursor = end
            }
        }
        // Даже если система отложит запрос нового таймлайна, вчерашних названий уже не будет.
        entries.append(TodayEntry(date: midnight, content: .openApp))
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    private func load(at now: Date) -> TodayContent {
        let access = EKEventStore.authorizationStatus(for: .event)
        guard access == .fullAccess || access == .notDetermined else { return .openApp }
        if let url = SnapshotFile.url, FileManager.default.fileExists(atPath: url.path) {
            do {
                let snapshot = try SnapshotFile.read(at: url)
                let age = now.timeIntervalSince(snapshot.writtenAt)
                if Calendar.current.isDate(snapshot.date, inSameDayAs: now), (0..<900).contains(age) {
                    return .snapshot(snapshot, direct: false)
                }
            } catch {
                CalendarLog.error("Чтение снимка виджета", error)
            }
        }
        guard access == .fullAccess else { return .openApp }
        return .snapshot(CalendarSource.snapshot(from: EKEventStore(), at: now), direct: true)
    }
}
