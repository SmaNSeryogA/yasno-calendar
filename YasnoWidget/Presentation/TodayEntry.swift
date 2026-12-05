import Foundation
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    let page: Date
    let events: [TodayEvent]?
    var monthEvents: [TodayEvent] = []

    static func example(at date: Date) -> Self {
        let layout = WidgetCalendar()
        let tomorrow = layout.day(date, plus: 1)
        let start = date.addingTimeInterval(25 * 60)
        let events = [
            TodayEvent(title: "Встреча в мастерской", start: start, end: start.addingTimeInterval(3600),
                       allDay: false, colorHex: "#24675D"),
            TodayEvent(title: "День города", start: tomorrow, end: layout.day(tomorrow, plus: 1),
                       allDay: true, colorHex: "#AD5B24"),
            TodayEvent(title: "Репетиция камерного оркестра", start: tomorrow.addingTimeInterval(18 * 3600),
                       end: tomorrow.addingTimeInterval(20 * 3600), allDay: false, colorHex: "#6158A1")
        ]
        return TodayEntry(date: date, page: date, events: events, monthEvents: events)
    }
}
