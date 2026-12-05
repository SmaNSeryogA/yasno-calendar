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
                .modifier(WidgetPaletteBackground())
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

struct WidgetPaletteBackground: ViewModifier {
    let overlay: Color
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var scheme
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    init(overlay: Color = .clear) {
        self.overlay = overlay
    }

    func body(content: Content) -> some View {
        let home = family == .systemSmall || family == .systemMedium || family == .systemLarge
        let usesPalette = home && showsBackground && renderingMode == .fullColor
        let colors = CalendarPalette.graphite.colors(for: scheme)
        Group {
            if usesPalette {
                content.foregroundStyle(colors.text.color, colors.secondaryText.color).tint(colors.accent.color)
            } else {
                content
            }
        }
        .containerBackground(for: .widget) {
            if usesPalette {
                colors.surface.color.overlay(overlay)
            } else {
                Color.clear
            }
        }
    }
}
