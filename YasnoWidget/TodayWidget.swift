import SwiftUI
import WidgetKit

protocol YasnoCalendarWidget: Widget {
    var kind: CalendarWidgetKind { get }
}

struct TodayWidget: YasnoCalendarWidget {
    let kind = CalendarWidgetKind.today
}

extension YasnoCalendarWidget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind.rawValue, provider: TodayProvider(kind: kind)) { entry in
            CalendarWidgetContainer(kind: kind, entry: entry)
                .environment(\.locale, CalendarStyle.russian)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName(Text(kind.name))
        .description(Text(kind.details))
        .supportedFamilies(kind.families)
    }
}

private struct CalendarWidgetContainer: View {
    let kind: CalendarWidgetKind
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    var body: some View {
        CalendarWidgetFace(kind: kind, entry: entry, family: family, showsBackground: showsBackground)
    }
}
