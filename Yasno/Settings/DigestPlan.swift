import Foundation

struct DigestTime: Codable, Equatable, Sendable {
    var enabled = false
    var hour: Int
    var minute = 0
}

struct DigestPreferences: Codable, Equatable, Sendable {
    var morning = DigestTime(hour: 8)
    var evening = DigestTime(hour: 20)
    var showFreeDay = false

    var hasEnabledSlot: Bool { morning.enabled || evening.enabled }
}

enum DigestSlot: String, CaseIterable {
    case morning, evening

    func time(in options: DigestPreferences) -> DigestTime {
        switch self {
        case .morning: return options.morning
        case .evening: return options.evening
        }
    }
}

struct DigestPlan {
    let slot: DigestSlot
    let fireAt: Date
    let agendaDay: Date

    static func deliveries(after now: Date, days: Int, options: DigestPreferences, calendar: Calendar) -> [Self] {
        guard days > 0 else { return [] }
        let today = calendar.startOfDay(for: now)

        return (0..<days).flatMap { offset -> [Self] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return [] }
            return DigestSlot.allCases.compactMap { slot in
                let time = slot.time(in: options)
                guard time.enabled, (0...23).contains(time.hour), (0...59).contains(time.minute),
                      let date = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day,
                                               matchingPolicy: .nextTime, repeatedTimePolicy: .first),
                      calendar.isDate(date, inSameDayAs: day), date > now,
                      let agendaDay = calendar.date(byAdding: .day, value: slot == .evening ? 1 : 0, to: day)
                else { return nil }
                return Self(slot: slot, fireAt: date, agendaDay: agendaDay)
            }
        }.sorted { $0.fireAt < $1.fireAt }
    }
}

enum DigestText {
    struct Copy {
        let freeDay: String
        let allDay: String
    }

    static func body(
        events: [TodayEvent],
        showFreeDay: Bool,
        copy: Copy,
        formatTime: (Date) -> String
    ) -> String? {
        guard !events.isEmpty else { return showFreeDay ? copy.freeDay : nil }
        return events.sorted(by: TodayEvent.precedes).map { event in
            let time = event.allDay ? copy.allDay : formatTime(event.start)
            let title = event.title.split(whereSeparator: { $0.isNewline }).joined(separator: " ")
            return "\(time) · \(title)"
        }.joined(separator: "\n")
    }
}
