import EventKit
import Foundation
import OSLog
import UserNotifications

actor DigestScheduler {
    struct Input: Equatable, Sendable {
        let preferences: DigestPreferences
        let hideDuplicateHolidays: Bool
    }

    nonisolated static let requestPrefix = "yasno.digest."
    private let center = UNUserNotificationCenter.current()
    private let logger = Logger(subsystem: "ru.yasno.calendar", category: "Digest")
    private var store: EKEventStore?
    private var nextInput: Input?
    private var refreshing = false

    func refresh(_ input: Input) async {
        nextInput = input
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }

        while let input = nextInput {
            nextInput = nil
            await reconcile(input)
        }
    }

    private func reconcile(_ input: Input) async {
        let pending = await center.pendingNotificationRequests()
            .filter { $0.identifier.hasPrefix(Self.requestPrefix) }
        let permission = await center.notificationSettings().authorizationStatus
        guard nextInput == nil else { return }
        guard input.preferences.hasEnabledSlot, Self.canDeliver(permission),
              EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier))
            return
        }

        let now = Date()
        let calendar = Calendar.current
        let plans = DigestPlan.deliveries(after: now, days: 14, options: input.preferences, calendar: calendar)

        let eventStore = store ?? EKEventStore()
        store = eventStore
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.timeZone = calendar.timeZone
        let copy = DigestText.Copy(freeDay: String(localized: "Свободный день"),
                                   allDay: String(localized: "Весь день"))
        var eventsByDay: [Date: [TodayEvent]] = [:]
        var desired = Set<String>()
        let existing = Dictionary(uniqueKeysWithValues: pending.map { ($0.identifier, $0) })

        for plan in plans {
            guard nextInput == nil else { return }
            if eventsByDay[plan.agendaDay] == nil {
                eventsByDay[plan.agendaDay] = CalendarSource.snapshot(from: eventStore, at: plan.agendaDay,
                    calendar: calendar, hideDuplicateHolidays: input.hideDuplicateHolidays).events
            }
            guard let body = DigestText.body(events: eventsByDay[plan.agendaDay] ?? [],
                                             showFreeDay: input.preferences.showFreeDay, copy: copy,
                                             formatTime: { formatter.string(from: $0) }),
                  plan.fireAt > Date() else { continue }

            let day = Int(calendar.startOfDay(for: plan.fireAt).timeIntervalSince1970)
            let identifier = "\(Self.requestPrefix)\(plan.slot.rawValue).\(day)"
            desired.insert(identifier)
            let title = plan.slot == .morning ? String(localized: "События на сегодня")
                                              : String(localized: "События на завтра")
            if let request = existing[identifier], request.content.title == title, request.content.body == body,
               (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() == plan.fireAt {
                continue
            }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default

            // An absolute instant preserves the selected occurrence when clocks move back.
            var utc = Calendar(identifier: .gregorian)
            utc.timeZone = .gmt
            let fire = utc.dateComponents([.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second],
                                          from: plan.fireAt)
            let trigger = UNCalendarNotificationTrigger(dateMatching: fire, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
            } catch {
                let code = (error as NSError).code
                logger.error("Could not schedule digest: \(code, privacy: .public)")
                // Do not keep a previous time or body if the replacement failed.
                center.removePendingNotificationRequests(withIdentifiers: [identifier])
            }
        }

        guard nextInput == nil else { return }
        let obsolete = Set(existing.keys).subtracting(desired)
        if !obsolete.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: Array(obsolete))
        }
    }

    nonisolated static func canDeliver(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral: return true
        case .notDetermined, .denied: return false
        @unknown default: return false
        }
    }
}
