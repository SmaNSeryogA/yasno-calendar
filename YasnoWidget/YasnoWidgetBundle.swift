import SwiftUI
import WidgetKit

@main
struct YasnoWidgetBundle: WidgetBundle {
    var body: some Widget {
        homeWidgets
        lockWidgets
        TasksWidget()
        CountdownWidget()
    }

    @WidgetBundleBuilder private var homeWidgets: some Widget {
        TodayWidget()
        NextEventWidget()
        CalendarMonthWidget()
        CalendarWeekWidget()
        agendaWidgets
    }

    @WidgetBundleBuilder private var agendaWidgets: some Widget {
        CalendarAgendaWidget()
        MonthAgendaWidget()
    }

    @WidgetBundleBuilder private var lockWidgets: some Widget {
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
