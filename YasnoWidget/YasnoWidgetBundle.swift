import SwiftUI
import WidgetKit

@main
struct YasnoWidgetBundle: WidgetBundle {
    var body: some Widget {
        HomeCalendarWidgets().body
        LockCalendarWidgets().body
        // Здесь при слиянии добавляются виджеты задач и отсчётов.
    }
}

private struct HomeCalendarWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        NextEventWidget()
        CalendarMonthWidget()
        CalendarWeekWidget()
        AgendaWidgets().body
    }
}

private struct AgendaWidgets: WidgetBundle {
    var body: some Widget {
        CalendarAgendaWidget()
        MonthAgendaWidget()
    }
}

private struct LockCalendarWidgets: WidgetBundle {
    var body: some Widget {
        MiniMonthWidget()
        NearestEventsWidget()
        TimeRemainingWidget()
        CalendarDateWidget()
    }
}

struct NextEventWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.next
}

struct CalendarMonthWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.month
}

struct CalendarWeekWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.week
}

struct CalendarAgendaWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.agenda
}

struct MonthAgendaWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.combined
}

struct MiniMonthWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.miniMonth
}

struct NearestEventsWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.nearest
}

struct TimeRemainingWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.ring
}

struct CalendarDateWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.date
}
