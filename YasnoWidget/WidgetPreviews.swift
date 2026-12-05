import SwiftUI
import WidgetKit

#Preview(as: .systemSmall) {
    TodayWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .systemMedium) {
    TodayWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .accessoryRectangular) {
    TodayWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .systemSmall) {
    NextEventWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .accessoryInline) {
    NextEventWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .systemMedium) {
    CalendarMonthWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .systemLarge) {
    CalendarMonthWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .systemMedium) {
    CalendarWeekWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .systemMedium) {
    CalendarAgendaWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .systemLarge) {
    CalendarAgendaWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .systemLarge) {
    MonthAgendaWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .accessoryRectangular) {
    MiniMonthWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .accessoryRectangular) {
    NearestEventsWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .accessoryCircular) {
    TimeRemainingWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .accessoryCircular) {
    CalendarDateWidget()
} timeline: {
    TodayEntry.example(at: Date())
}

#Preview(as: .accessoryInline) {
    CalendarDateWidget()
} timeline: {
    TodayEntry.example(at: Date())
}
