import EventKit
import WidgetKit

enum TodayContent {
    case snapshot(TodaySnapshot, direct: Bool)
    case openApp
    case noContainer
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
        let nextDay: TodayContent
        switch content {
        case .noContainer: nextDay = .noContainer
        default: nextDay = .openApp
        }
        entries.append(TodayEntry(date: midnight, content: nextDay))
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    private func load(at now: Date) -> TodayContent {
        if let url = SnapshotFile.url {
            do {
                let snapshot = try SnapshotFile.read(at: url)
                guard Calendar.current.isDate(snapshot.date, inSameDayAs: now) else { return .openApp }
                return .snapshot(snapshot, direct: false)
            } catch CocoaError.fileReadNoPermission {
                return directRead(at: now)
            } catch {
                return .openApp
            }
        }
        return directRead(at: now)
    }

    private func directRead(at now: Date) -> TodayContent {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return .noContainer }
        return .snapshot(CalendarSource.snapshot(from: EKEventStore(), at: now), direct: true)
    }
}
