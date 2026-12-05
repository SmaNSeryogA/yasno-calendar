import Foundation

enum CountdownTint: String, Codable, CaseIterable {
    case sage = "#438478"
    case rose = "#AC6283"
    case ocean = "#4682AD"
    case sand = "#B37A42"

    var name: String {
        switch self {
        case .sage: return "Шалфей"
        case .rose: return "Сакура"
        case .ocean: return "Океан"
        case .sand: return "Песок"
        }
    }
}

struct CountdownMetadata: Equatable, Codable {
    let id: UUID
    let emoji: String
    let color: CountdownTint

    private static let prefix = "yasno.countdown.v1 "

    func note() throws -> String {
        Self.prefix + String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    static func read(_ note: String?) -> Self? {
        guard let line = note?.components(separatedBy: .newlines).first(where: { $0.hasPrefix(prefix) }) else {
            return nil
        }
        return try? JSONDecoder().decode(Self.self, from: Data(line.dropFirst(prefix.count).utf8))
    }
}

struct CountdownOccurrence: Identifiable {
    var id: UUID { metadata.id }
    let title: String
    let date: Date
    let metadata: CountdownMetadata

    var heading: String {
        title.lowercased(with: Locale(identifier: "ru_RU")) == "отпуск" ? "До отпуска" : title
    }

    func days(at now: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                to: calendar.startOfDay(for: date)).day ?? 0
    }

    func label(at now: Date, calendar: Calendar = .current, compact: Bool = false) -> String {
        let days = days(at: now, calendar: calendar)
        if days < 0 { return "В архиве" }
        if days == 0 { return "Сегодня" }
        if compact { return "\(days) дн." }
        let word: String
        switch (days % 100, days % 10) {
        case (11...14, _): word = "дней"
        case (_, 1): word = "день"
        case (_, 2...4): word = "дня"
        default: word = "дней"
        }
        return "\(days) \(word)"
    }

    static func alarmOffset(daysBefore: Int, event: Date, calendar: Calendar) -> TimeInterval? {
        let start = calendar.startOfDay(for: event)
        guard let day = calendar.date(byAdding: .day, value: -daysBefore, to: start),
              let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) else { return nil }
        return morning.timeIntervalSince(start)
    }

    // EventKit возвращает реальные вхождения серии, включая правки и пропуски.
    // Берём ближайшее будущее, а для закончившейся серии сохраняем последнее прошлое.
    static func cards(from occurrences: [Self], at now: Date, calendar: Calendar = .current) -> (upcoming: [Self], archive: [Self]) {
        let today = calendar.startOfDay(for: now)
        var bySeries: [UUID: Self] = [:]
        for event in occurrences {
            if let previous = bySeries[event.id] {
                if previous.date >= today && (event.date < today || previous.date <= event.date) { continue }
                if previous.date < today && event.date < previous.date { continue }
            }
            bySeries[event.id] = event
        }
        let sorted = bySeries.values.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            if $0.title != $1.title { return $0.title < $1.title }
            return $0.id.uuidString < $1.id.uuidString
        }
        return (sorted.filter { $0.date >= today }, Array(sorted.filter { $0.date < today }.reversed()))
    }
}
