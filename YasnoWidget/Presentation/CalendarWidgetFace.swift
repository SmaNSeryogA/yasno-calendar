import SwiftUI
import WidgetKit

struct CalendarWidgetFace: View {
    let kind: CalendarWidgetKind
    let entry: TodayEntry
    let family: WidgetFamily
    let showsBackground: Bool
    let layout = WidgetCalendar()

    @ViewBuilder var body: some View {
        if let events = entry.events {
            switch kind {
            case .today: today(events)
            case .next: next(events)
            case .month, .combined:
                VStack(spacing: 4) {
                    WidgetPageHeader(kind: kind, date: entry.page)
                    WidgetMonthGrid(anchor: entry.page, today: entry.date, events: entry.monthEvents, mini: false)
                    if kind == .combined {
                        Divider()
                        WidgetAgenda(date: entry.date, today: entry.date, events: events, columns: true, limit: 2)
                    }
                }
            case .miniMonth:
                WidgetMonthGrid(anchor: entry.date, today: entry.date, events: events, mini: true)
            case .week:
                WidgetWeek(date: entry.date, events: events)
            case .agenda:
                VStack(alignment: .leading, spacing: 5) {
                    WidgetPageHeader(kind: .agenda, date: entry.page)
                    WidgetAgenda(date: entry.page, today: entry.date, events: events,
                                 columns: family == .systemMedium, limit: family == .systemMedium ? 3 : 5)
                    Spacer(minLength: 0)
                }
            case .nearest:
                nearest(events)
            case .ring:
                WidgetRemainingRing(event: layout.nextEvent(events, at: entry.date), date: entry.date)
            case .date:
                dateFace
            }
        } else {
            Text("Откройте Ясно, чтобы дать доступ")
                .font(family == .accessoryCircular ? .system(size: 9, weight: .medium) : .caption)
                .multilineTextAlignment(family == .accessoryCircular ? .center : .leading)
                .minimumScaleFactor(0.65)
        }
    }

    private func today(_ events: [TodayEvent]) -> some View {
        let standby = family == .systemSmall && !showsBackground
        let compact = family == .accessoryRectangular
        let remaining = layout.nearest(events, at: entry.date, limit: compact || standby ? 1 : 3)
        return VStack(alignment: .leading, spacing: compact ? 1 : 4) {
            if family == .systemSmall {
                Text(entry.date.formatted(.dateTime.locale(CalendarStyle.russian).weekday(.wide)).capitalized)
                    .font(standby ? .headline : .caption.bold())
                Text(String(layout.calendar.component(.day, from: entry.date)))
                    .font(.system(size: standby ? 56 : 32, weight: .semibold, design: .rounded))
            } else {
                Text(entry.date.formatted(.dateTime.locale(CalendarStyle.russian).weekday(.wide).day().month(.abbreviated)))
                    .font(compact ? .caption.bold() : .headline)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .widgetAccentable()
            }
            if remaining.isEmpty {
                Text("Ближайших событий нет").font(.caption)
            }
            ForEach(remaining.indices, id: \.self) { index in
                WidgetEventRow(event: remaining[index])
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder private func next(_ events: [TodayEvent]) -> some View {
        if let event = layout.nextEvent(events, at: entry.date) {
            let time = event.allDay ? "Весь день" : CalendarStyle.time(event.start)
            if family == .accessoryInline {
                Text("\(inlineDate(event))\(time) · \(event.title)").privacySensitive()
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    Label("Далее", systemImage: "clock").font(.caption).widgetAccentable()
                    Text(event.title).font(.title3.bold()).lineLimit(3).minimumScaleFactor(0.8)
                    Text("\(inlineDate(event))\(time)").font(.caption)
                    if event.start > entry.date {
                        Text("через \(event.start, style: .relative)").monospacedDigit()
                    } else {
                        Text(event.allDay ? "Сегодня" : "Сейчас")
                    }
                }
                .font(.subheadline).lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .privacySensitive()
            }
        } else {
            Text("Ближайших событий нет").font(.caption)
        }
    }

    private func inlineDate(_ event: TodayEvent) -> String {
        guard event.start > entry.date && !layout.calendar.isDate(event.start, inSameDayAs: entry.date) else { return "" }
        return event.start.formatted(.dateTime.locale(CalendarStyle.russian).day().month(.abbreviated)) + " · "
    }

    @ViewBuilder private func nearest(_ events: [TodayEvent]) -> some View {
        let items = layout.nearest(events, at: entry.date)
        if items.isEmpty {
            Text("Ближайших событий нет").font(.caption)
        } else {
            VStack(alignment: .leading, spacing: 1) {
                ForEach(items.indices, id: \.self) { index in
                    let event = items[index]
                    let date = max(layout.day(entry.date), layout.day(event.start))
                    HStack(spacing: 4) {
                        Text("\(layout.calendar.component(.day, from: date)) \(WidgetCalendar.weekdays[layout.weekdayIndex(date)])")
                            .monospacedDigit().fixedSize()
                        Text(event.title).bold().lineLimit(1).truncationMode(.tail)
                    }
                }
            }
            .font(.caption).frame(maxWidth: .infinity, alignment: .leading)
            .privacySensitive()
        }
    }

    @ViewBuilder private var dateFace: some View {
        let day = layout.calendar.component(.day, from: entry.date)
        let weekday = WidgetCalendar.weekdays[layout.weekdayIndex(entry.date)]
        if family == .accessoryInline {
            Text("\(day) \(weekday)")
        } else {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text(weekday).font(.caption2.bold())
                    Text(String(day)).font(.title2.bold().monospacedDigit())
                }
            }
        }
    }
}

private struct WidgetRemainingRing: View {
    let event: TodayEvent?
    let date: Date

    var body: some View {
        if let event {
            let seconds = max(0, event.start.timeIntervalSince(date))
            let remaining = min(1, seconds / 3600)
            ZStack {
                Circle().strokeBorder(Color.secondary.opacity(0.35), lineWidth: 4)
                Circle().inset(by: 2).trim(from: 0, to: CGFloat(remaining))
                    .stroke(style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90)).widgetAccentable()
                if seconds > 0 {
                    Text(event.start, style: .relative)
                        .font(.caption2.bold()).multilineTextAlignment(.center)
                        .lineLimit(2).minimumScaleFactor(0.65).padding(5)
                } else {
                    Image(systemName: event.allDay ? "calendar" : "clock.fill")
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(verbatim: event.title))
            .accessibilityValue(seconds > 0 ? Text(event.start, style: .relative) : Text("Сейчас"))
            .privacySensitive()
        } else {
            Text("Нет событий").font(.caption2).multilineTextAlignment(.center)
        }
    }
}

struct WidgetEventRow: View {
    let event: TodayEvent

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(CalendarStyle.color(event.colorHex)).frame(width: 5, height: 5)
            Text(event.allDay ? "Весь день" : CalendarStyle.time(event.start))
                .foregroundStyle(.secondary).fixedSize()
            Text(event.title).lineLimit(1).truncationMode(.tail)
        }
        .font(.caption).privacySensitive()
    }
}
