import AppIntents
import SwiftUI
import WidgetKit

struct WidgetPageHeader: View {
    let kind: CalendarWidgetKind
    let date: Date
    let layout = WidgetCalendar()

    private var title: String {
        guard kind.hasMonthGrid else { return "Повестка" }
        let index = layout.calendar.component(.month, from: date) - 1
        let name = layout.calendar.standaloneMonthSymbols[index].capitalized
        return "\(name) \(layout.calendar.component(.year, from: date))"
    }

    var body: some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.headline).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            arrow(-1)
            arrow(1)
        }
    }

    private func arrow(_ step: Int) -> some View {
        let target = kind.hasMonthGrid ? layout.month(date, plus: step) : layout.day(date, plus: step)
        return Button(intent: WidgetPageIntent(kind: kind, target: target)) {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                .font(.caption.bold()).frame(width: 44, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.hasMonthGrid
                            ? (step < 0 ? "Предыдущий месяц" : "Следующий месяц")
                            : (step < 0 ? "Предыдущий день" : "Следующий день"))
    }
}

struct WidgetMonthGrid: View {
    let anchor: Date
    let today: Date
    let events: [TodayEvent]
    let mini: Bool
    let layout = WidgetCalendar()

    var body: some View {
        let days = mini ? layout.miniMonth(anchor) : layout.monthGrid(anchor)
        let rows = days.count / 7
        GeometryReader { proxy in
            let header = min(mini ? 11.0 : 14.0, proxy.size.height / CGFloat(rows + 1))
            let height = max(1, (proxy.size.height - header) / CGFloat(rows))
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(WidgetCalendar.weekdays, id: \.self) { name in
                        Text(name).font(.system(size: mini ? 8 : 10, weight: .semibold))
                            .foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    }
                }.frame(height: header)
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { column in
                            cell(days[row * 7 + column], height: height)
                        }
                    }
                }
            }
        }
    }

    private func cell(_ date: Date, height: CGFloat) -> some View {
        let isToday = layout.calendar.isDate(date, inSameDayAs: today)
        let inMonth = layout.calendar.isDate(date, equalTo: anchor, toGranularity: .month)
        let matches = layout.events(on: date, in: events)
        let diameter = max(1, min(mini ? 14 : 24, height - 3))
        let ink = mini ? Color.primary : CalendarStyle.accent
        return VStack(spacing: 0) {
            Text(String(layout.calendar.component(.day, from: date)))
                .font(.system(size: min(diameter * 0.66, mini ? 11 : 16), weight: isToday ? .bold : .regular))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                .foregroundStyle(isToday ? ink : (inMonth || mini ? Color.primary : .secondary))
                .frame(minWidth: diameter, minHeight: diameter)
                .background { if isToday { Circle().strokeBorder(ink, lineWidth: 1) } }
            HStack(spacing: 1) {
                ForEach(Array(matches.prefix(mini ? 1 : 3).indices), id: \.self) { index in
                    Circle().fill(mini ? Color.primary : CalendarStyle.color(matches[index].colorHex))
                        .frame(width: mini ? 2 : 3, height: mini ? 2 : 3)
                }
            }.frame(height: 3)
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(date.formatted(.dateTime.locale(CalendarStyle.russian).day().month(.wide))))
        .accessibilityValue(Text(isToday ? "Сегодня, событий: \(matches.count)" : "Событий: \(matches.count)"))
    }
}

struct WidgetWeek: View {
    let date: Date
    let events: [TodayEvent]
    let layout = WidgetCalendar()

    var body: some View {
        let days = layout.week(date)
        VStack(alignment: .leading, spacing: 4) {
            Text("Неделя").font(.headline)
            HStack(alignment: .top, spacing: 2) {
                ForEach(days, id: \.self) { day in
                    let items = layout.events(on: day, in: events)
                    VStack(spacing: 2) {
                        Text(WidgetCalendar.weekdays[layout.weekdayIndex(day)]).foregroundStyle(.secondary)
                        Text(String(layout.calendar.component(.day, from: day))).font(.caption.bold())
                            .frame(width: 21, height: 21)
                            .background {
                                if layout.calendar.isDate(day, inSameDayAs: date) {
                                    Circle().strokeBorder(CalendarStyle.accent)
                                }
                            }
                        ForEach(Array(items.prefix(2).indices), id: \.self) { index in
                            let event = items[index]
                            VStack(spacing: 0) {
                                Text(event.allDay ? "Весь день" : CalendarStyle.time(event.start))
                                    .fontWeight(.semibold)
                                Text(event.title)
                            }
                            .lineLimit(1).padding(.horizontal, 1)
                            .frame(maxWidth: .infinity)
                            .background(CalendarStyle.color(event.colorHex).opacity(0.15), in: RoundedRectangle(cornerRadius: 3))
                            .privacySensitive()
                        }
                        if items.count > 2 { Text("+\(items.count - 2)").foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .font(.system(size: 10))
            Spacer(minLength: 0)
        }
    }
}

struct WidgetAgenda: View {
    let date: Date
    let today: Date
    let events: [TodayEvent]
    let columns: Bool
    let limit: Int
    let layout = WidgetCalendar()

    var body: some View {
        if columns {
            HStack(alignment: .top, spacing: 6) {
                section(date)
                Divider()
                section(layout.day(date, plus: 1))
            }.fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                section(date)
                Divider()
                section(layout.day(date, plus: 1))
            }
        }
    }

    private func section(_ day: Date) -> some View {
        let items = layout.events(on: day, in: events)
        let title: String
        if layout.day(day) == layout.day(today) {
            title = "Сегодня"
        } else if layout.day(day) == layout.day(today, plus: 1) {
            title = "Завтра"
        } else {
            title = day.formatted(.dateTime.locale(CalendarStyle.russian).day().month(.abbreviated))
        }
        return VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.subheadline.bold()).widgetAccentable()
            if items.isEmpty { Text("Событий нет").font(.caption).foregroundStyle(.secondary) }
            ForEach(Array(items.prefix(limit).indices), id: \.self) { index in
                WidgetEventRow(event: items[index])
            }
            if items.count > limit {
                Text("Ещё \(items.count - limit)").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
