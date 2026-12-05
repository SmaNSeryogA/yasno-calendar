import Foundation

enum CalendarMode: String, CaseIterable {
    case month = "Месяц", week = "Неделя", day = "День"

    func zoom(_ scale: CGFloat) -> Self {
        if scale > 1.18 { return self == .month ? .week : .day }
        if scale < 0.85 { return self == .day ? .week : .month }
        return self
    }
}

struct CalendarLayout {
    var calendar: Calendar

    init(calendar: Calendar) {
        self.calendar = calendar
    }

    init(timeZone: TimeZone = .autoupdatingCurrent) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ru_RU")
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        self.calendar = calendar
    }

    func adding(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date)!
    }

    func dates(from start: Date, count: Int) -> [Date] {
        (0..<count).map { adding($0, to: calendar.startOfDay(for: start)) }
    }

    func days(for date: Date, mode: CalendarMode, count: Int) -> [Date] {
        switch mode {
        case .month:
            let first = calendar.dateInterval(of: .month, for: date)!.start
            return dates(from: calendar.dateInterval(of: .weekOfYear, for: first)!.start, count: 42)
        case .week:
            let first = count == 3 ? date : calendar.dateInterval(of: .weekOfYear, for: date)!.start
            return dates(from: first, count: count)
        case .day:
            return [calendar.startOfDay(for: date)]
        }
    }

    func dayInterval(_ date: Date) -> DateInterval {
        calendar.dateInterval(of: .day, for: date)!
    }
}

struct DayPlacement: Identifiable {
    var id: OccurrenceID { event.id }
    let event: CalendarEvent
    let start: TimeInterval
    let end: TimeInterval
    let column: Int
    var columns: Int
}

// Время отсчитываем от местной полуночи. При переводе часов сутки могут длиться 23 или 25 часов.
func dayPlacements(_ events: [CalendarEvent], in day: DateInterval, minimumDuration: TimeInterval = 0) -> [DayPlacement] {
    let timed = events.filter { !$0.draft.allDay && $0.overlaps(day) }.sorted {
        if $0.draft.start != $1.draft.start { return $0.draft.start < $1.draft.start }
        if $0.draft.end != $1.draft.end { return $0.draft.end > $1.draft.end }
        return $0.id.item < $1.id.item
    }
    var result: [DayPlacement] = []
    var columnEnds: [TimeInterval] = []
    var groupStart = 0

    func finishGroup() {
        for index in groupStart..<result.count { result[index].columns = columnEnds.count }
    }

    for event in timed {
        let latestStart = max(0, day.duration - minimumDuration)
        let start = min(latestStart, max(0, event.draft.start.timeIntervalSince(day.start)))
        let end = min(day.duration, max(start + minimumDuration, event.draft.end.timeIntervalSince(day.start)))
        if columnEnds.allSatisfy({ $0 <= start }) {
            finishGroup()
            groupStart = result.count
            columnEnds.removeAll(keepingCapacity: true)
        }
        let column = columnEnds.firstIndex(where: { $0 <= start }) ?? columnEnds.count
        if column == columnEnds.count { columnEnds.append(end) } else { columnEnds[column] = end }
        result.append(DayPlacement(event: event, start: start, end: end, column: column, columns: 1))
    }
    finishGroup()
    return result
}
