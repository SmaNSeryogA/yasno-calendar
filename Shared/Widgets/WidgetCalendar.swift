import Foundation

/// Даты ячеек считаются в местном часовом поясе, включая дни перевода часов.
struct WidgetCalendar {
    let calendar: Calendar

    init(timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ru_RU")
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2
        self.calendar = calendar
    }

    static let weekdays = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    func day(_ date: Date, plus count: Int = 0) -> Date {
        calendar.date(byAdding: .day, value: count, to: calendar.startOfDay(for: date))!
    }

    func month(_ date: Date, plus count: Int = 0) -> Date {
        let first = calendar.dateInterval(of: .month, for: date)!.start
        return calendar.date(byAdding: .month, value: count, to: first)!
    }

    func weekdayIndex(_ date: Date) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    func week(_ date: Date) -> [Date] {
        let monday = day(date, plus: -weekdayIndex(date))
        return (0..<7).map { day(monday, plus: $0) }
    }

    func miniMonth(_ date: Date) -> [Date] {
        let monday = day(date, plus: -weekdayIndex(date) - 7)
        return (0..<21).map { day(monday, plus: $0) }
    }

    func monthGrid(_ date: Date) -> [Date] {
        let first = month(date)
        let padding = weekdayIndex(first)
        let length = calendar.range(of: .day, in: .month, for: first)!.count
        let cellCount = ((padding + length + 6) / 7) * 7
        return (0..<cellCount).map { day(first, plus: $0 - padding) }
    }

    func events(on date: Date, in events: [TodayEvent]) -> [TodayEvent] {
        let start = day(date)
        let end = day(date, plus: 1)
        return events.filter {
            $0.start < end && ($0.end > start || $0.start == $0.end && $0.start >= start)
        }.sorted(by: TodayEvent.precedes)
    }

    /// Сначала события сегодняшнего дня, включая продолжающиеся и весь-день.
    /// Завтрашний праздник не должен опережать сегодняшнюю встречу.
    func nearest(_ events: [TodayEvent], at date: Date, limit: Int = 3) -> [TodayEvent] {
        let today = day(date)
        let remaining = events.filter { $0.end > date || $0.start == date }
        let sorted = remaining.sorted { left, right in
            let lhs = max(today, day(left.start))
            let rhs = max(today, day(right.start))
            return lhs == rhs ? TodayEvent.precedes(left, right) : lhs < rhs
        }
        return Array(sorted.prefix(limit))
    }

    func nextEvent(_ events: [TodayEvent], at date: Date) -> TodayEvent? {
        // Праздник длится до полуночи, но отсчёт уже идёт до следующей встречи.
        let future = events.filter { $0.start > date }.min { left, right in
            if left.start != right.start { return left.start < right.start }
            return TodayEvent.precedes(left, right)
        }
        return future ?? nearest(events, at: date, limit: 1).first
    }

    func timelineDates(from now: Date, events: [TodayEvent]) -> [Date] {
        let midnight = day(now, plus: 1)
        var dates: Set<Date> = [now, midnight]
        for event in events {
            for boundary in [event.start, event.end] where boundary > now && boundary < midnight {
                dates.insert(boundary)
            }
            if event.start == event.end && event.start >= now && event.start < midnight {
                dates.insert(min(midnight, event.start.addingTimeInterval(1)))
            }
        }
        return dates.sorted()
    }
}
