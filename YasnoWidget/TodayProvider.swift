import EventKit
import Foundation
import WidgetKit

struct TodayProvider: TimelineProvider {
    let kind: CalendarWidgetKind
    let layout = WidgetCalendar()

    func placeholder(in context: Context) -> TodayEntry { .example(at: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let now = Date()
        completion(context.isPreview ? .example(at: now) : load(at: now, snapshot: todaySnapshot(on: now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        let midnight = layout.day(now, plus: 1)
        let snapshot = todaySnapshot(on: now)
        let first = load(at: now, snapshot: snapshot)
        let events = first.events ?? []
        var changes = kind.needsNearest || kind == .today ? layout.timelineDates(from: now, events: events) : [now]
        if kind == .ring {
            // В последний час до ближайшего старта кольцо меняется каждые пять минут.
            var previous = now
            for start in Set(events.map(\.start).filter { $0 > now }).sorted() {
                let ticks = stride(from: 5, through: 60, by: 5).map {
                    start.addingTimeInterval(Double(-60 * $0))
                }
                changes += ticks.filter { $0 > previous && $0 < midnight }
                previous = start
                if previous >= midnight { break }
            }
        }
        let scheduled = Set(changes.filter { $0 < midnight }).sorted()
        let boundaries = scheduled.prefix(32)
        var entries = boundaries.map {
            TodayEntry(date: $0, page: first.page, events: first.events, monthEvents: first.monthEvents)
        }
        if kind.needsNearest {
            entries.append(TodayEntry(date: midnight, page: midnight, events: first.events))
        } else {
            entries.append(load(at: midnight))
        }
        let nextChange = scheduled.dropFirst(boundaries.count).first ?? midnight
        let reloadBy = (snapshot?.writtenAt ?? now).addingTimeInterval(kind == .today ? 15 * 60 : 30 * 60)
        let refresh = min(nextChange, reloadBy)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    private func load(at date: Date, snapshot: TodaySnapshot? = nil) -> TodayEntry {
        let page = WidgetPageIntent.page(for: kind, at: date, layout: layout)
        let midnight = layout.day(date, plus: 1)
        func read(_ dates: [Date], lookAhead: Bool = false) -> [TodayEvent]? {
            guard let first = dates.first, let last = dates.last else { return [] }
            let interval = DateInterval(start: layout.day(first), end: layout.day(last, plus: 1))
            return WidgetEventReader.read(dates: interval, lookAhead: lookAhead, midnight: midnight, layout: layout)
        }

        var grid: [TodayEvent] = []
        let events: [TodayEvent]?
        switch kind {
        case .month, .combined:
            let days = layout.monthGrid(page)
            guard let month = read(days) else { return TodayEntry(date: date, page: page, events: nil) }
            grid = month
            if kind == .month {
                events = []
            } else if days.contains(layout.day(date)) && days.contains(midnight) {
                events = month.filter { $0.start < layout.day(midnight, plus: 1) && $0.end >= layout.day(date) }
            } else {
                events = read([date, midnight])
            }
        case .miniMonth: events = read(layout.miniMonth(date))
        case .week: events = read(layout.week(date))
        case .agenda: events = read([page, layout.day(page, plus: 1)])
        case .next, .ring, .nearest: events = read([date, midnight], lookAhead: true)
        case .today: events = snapshot?.events ?? read([date])
        case .date: events = WidgetEventReader.hasAccess ? [] : nil
        }
        return TodayEntry(date: date, page: page, events: events, monthEvents: grid)
    }

    private func todaySnapshot(on date: Date) -> TodaySnapshot? {
        guard kind == .today else { return nil }
        let status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess || status == .notDetermined,
              let url = SnapshotFile.url, FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let snapshot = try SnapshotFile.read(at: url)
            guard layout.calendar.isDate(snapshot.date, inSameDayAs: date),
                  (0..<900).contains(date.timeIntervalSince(snapshot.writtenAt)) else { return nil }
            return snapshot
        } catch {
            CalendarLog.error("Чтение снимка виджета", error)
            return nil
        }
    }
}
