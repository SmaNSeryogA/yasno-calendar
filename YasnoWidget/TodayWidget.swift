import SwiftUI
import WidgetKit

@main
struct YasnoWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        TasksWidget()
        CountdownWidget()
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YasnoToday", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .environment(\.locale, CalendarStyle.russian)
        }
        .configurationDisplayName("Сегодня")
        .description("Ближайшие события из ваших календарей.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var scheme
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    private var onLockScreen: Bool { family == .accessoryRectangular }
    private var usesPalette: Bool { !onLockScreen && showsBackground && renderingMode == .fullColor }
    private var colors: PaletteColors { CalendarPalette.graphite.colors(for: scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: onLockScreen ? 1 : 5) {
            Text(entry.date.formatted(.dateTime.locale(CalendarStyle.russian).weekday(.wide).day().month(.abbreviated)))
                .font(onLockScreen ? .caption.bold() : .headline)
                .foregroundStyle(usesPalette ? colors.accent.color : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            switch entry.content {
            case .openApp:
                Text("Откройте Ясно, чтобы показать события")
                    .font(.caption)
            case let .snapshot(snapshot, direct):
                let events = Array(snapshot.upcoming(at: entry.date).prefix(onLockScreen ? 1 : 3))
                if events.isEmpty {
                    Text("Ближайших событий нет").font(.caption)
                }
                ForEach(events.indices, id: \.self) { index in
                    let event = events[index]
                    HStack(spacing: 4) {
                        if !onLockScreen {
                            Circle().fill(CalendarStyle.color(event.colorHex)).frame(width: 6, height: 6)
                        }
                        Text(event.allDay ? "Весь день" : CalendarStyle.time(event.start))
                            .foregroundStyle(usesPalette ? colors.secondaryText.color : Color.secondary)
                        Text(event.title)
                    }
                    .font(.caption)
                    .lineLimit(1)
                    .privacySensitive()
                }
                if direct {
                    Text("прямое чтение").font(.caption2)
                        .foregroundStyle(usesPalette ? colors.secondaryText.color : Color.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(usesPalette ? colors.text.color : Color.primary)
        .containerBackground(for: .widget) {
            usesPalette ? colors.surface.color : Color.clear
        }
    }
}
