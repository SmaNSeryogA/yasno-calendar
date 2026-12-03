import Foundation

struct TodayEvent: Codable, Equatable {
    let title: String
    let start: Date
    let end: Date
    let allDay: Bool
    let colorHex: String

    static func precedes(_ lhs: Self, _ rhs: Self) -> Bool {
        if lhs.allDay != rhs.allDay { return lhs.allDay }
        if lhs.start != rhs.start { return lhs.start < rhs.start }
        if lhs.end != rhs.end { return lhs.end < rhs.end }
        if lhs.title != rhs.title { return lhs.title < rhs.title }
        return lhs.colorHex < rhs.colorHex
    }
}

struct TodaySnapshot: Codable, Equatable {
    let date: Date
    let events: [TodayEvent]
    let writtenAt: Date

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> Self {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return try decoder.decode(Self.self, from: data)
    }

    func upcoming(at now: Date, calendar: Calendar = .current) -> [TodayEvent] {
        guard calendar.isDate(date, inSameDayAs: now),
              let day = calendar.dateInterval(of: .day, for: now) else { return [] }

        let remaining = events.filter { event in
            event.start < day.end && event.end > now
        }
        return Array(remaining.sorted(by: TodayEvent.precedes).prefix(3))
    }
}
