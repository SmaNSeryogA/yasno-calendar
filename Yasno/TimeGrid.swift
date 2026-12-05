import SwiftUI

struct TimeGrid: View {
    let days: [Date]
    let selected: Date
    let events: [Date: [CalendarEvent]]
    let select: (Date) -> Void
    let create: (Date) -> Void
    let open: (CalendarEvent) -> Void

    @ScaledMetric(relativeTo: .body) private var hourHeight: CGFloat = 64
    @Environment(\.yasnoColors) private var colors
    @Environment(\.calendar) private var calendar

    private var layout: CalendarLayout { CalendarLayout(calendar: calendar) }

    private struct Column: Identifiable {
        var id: Date { day.start }
        let day: DateInterval
        let allDay: [CalendarEvent]
        let slots: [DayPlacement]
        let width: CGFloat
    }

    private func columns(in width: CGFloat) -> [Column] {
        let standard = max(44, (width - 48) / CGFloat(max(1, days.count)))
        return days.map { date in
            let day = layout.dayInterval(date)
            let items = events[date] ?? []
            let slots = dayPlacements(items, in: day, minimumDuration: 44 * 3600 / Double(hourHeight))
            return Column(day: day, allDay: items.filter(\.draft.allDay), slots: slots,
                          width: max(standard, CGFloat(slots.map(\.columns).max() ?? 1) * 46))
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let columns = self.columns(in: geometry.size.width)
            let longest = columns.max { $0.day.duration < $1.day.duration }?.day ?? layout.dayInterval(selected)
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 0) {
                        Color.clear.frame(width: 48, height: 1)
                        ForEach(columns) { column in
                            Button { select(column.id) } label: {
                                VStack(spacing: 2) {
                                    Text(column.id.formatted(.dateTime.locale(CalendarStyle.russian).weekday(.abbreviated)))
                                        .font(.caption)
                                    Text(column.id.formatted(.dateTime.day())).font(.headline)
                                }
                                .frame(width: column.width, height: 48)
                                .background(layout.calendar.isDateInToday(column.id) ? colors.accent.color.opacity(0.15) : .clear,
                                            in: RoundedRectangle(cornerRadius: 10))
                                .overlay(alignment: .bottom) {
                                    if layout.calendar.isDate(column.id, inSameDayAs: selected) {
                                        Capsule().fill(colors.accent.color).frame(width: 18, height: 2)
                                    }
                                }
                            }
                            .simultaneousGesture(LongPressGesture().onEnded { _ in create(column.id) })
                            .accessibilityAction(named: Text("Создать событие")) { create(column.id) }
                        }
                    }
                    let allDayCount = columns.map { $0.allDay.count }.max() ?? 0
                    if allDayCount > 0 {
                        ScrollView {
                            HStack(alignment: .top, spacing: 0) {
                                Text("Весь день").font(.caption2).foregroundStyle(colors.secondaryText.color).frame(width: 48)
                                ForEach(columns) { column in
                                    VStack(spacing: 0) {
                                        ForEach(column.allDay) { item in
                                            let chip = colors.chip(for: item.calendar.colorHex)
                                            Button { open(item) } label: {
                                                Text(item.title).font(.caption.weight(.medium)).lineLimit(2)
                                                    .frame(maxWidth: .infinity, minHeight: 44)
                                                    .foregroundStyle(chip.text.color)
                                                    .background(chip.fill.color,
                                                                in: RoundedRectangle(cornerRadius: 6))
                                            }
                                            .accessibilityLabel("Весь день, \(item.title)")
                                        }
                                    }.frame(width: column.width)
                                }
                            }
                        }.frame(height: min(geometry.size.height * 0.25, CGFloat(allDayCount) * 44))
                    }
                    Divider()
                    ScrollViewReader { proxy in
                        ScrollView {
                            HStack(alignment: .top, spacing: 0) {
                                VStack(alignment: .trailing, spacing: 0) {
                                    ForEach(0..<Int(ceil(longest.duration / 3600)), id: \.self) { hour in
                                        Text(CalendarStyle.time(longest.start.addingTimeInterval(Double(hour) * 3600)))
                                            .font(.caption2.monospacedDigit()).foregroundStyle(colors.secondaryText.color)
                                            .frame(width: 46, height: hourHeight, alignment: .topTrailing)
                                            .id(hour)
                                    }
                                }.frame(width: 48)
                                ForEach(columns) { column in lane(column, reference: longest) }
                            }
                        }
                        .onAppear {
                            let first = columns.flatMap(\.slots).map(\.start).min() ?? 9 * 3600
                            proxy.scrollTo(max(0, Int(first / 3600) - 1), anchor: .top)
                        }
                    }
                }
                .frame(height: geometry.size.height)
            }
            .buttonStyle(.plain)
        }
        .background(colors.surface.color, in: RoundedRectangle(cornerRadius: 14))
    }

    // В неделю перевода часов соседние дни делят одну шкалу. Переносим на неё местное время каждой колонки.
    private func axisTime(_ elapsed: TimeInterval, day: DateInterval, reference: DateInterval) -> CGFloat {
        if day.duration == reference.duration { return CGFloat(elapsed / 3600) * hourHeight }
        if elapsed >= day.duration { return CGFloat(reference.duration / 3600) * hourHeight }
        let time = layout.calendar.dateComponents([.hour, .minute, .second], from: day.start.addingTimeInterval(elapsed))
        let onAxis = layout.calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0,
                                          second: time.second ?? 0, of: reference.start,
                                          matchingPolicy: .nextTime, repeatedTimePolicy: .first)
        return CGFloat((onAxis?.timeIntervalSince(reference.start) ?? elapsed) / 3600) * hourHeight
    }

    private func lane(_ column: Column, reference: DateInterval) -> some View {
        let height = CGFloat(reference.duration / 3600) * hourHeight
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(layout.calendar.isDateInWeekend(column.id) ? colors.accent.color.opacity(0.06) : .clear)
                .overlay(alignment: .leading) { Divider() }
                .onLongPressGesture { create(column.id) }
            ForEach(0..<Int(ceil(reference.duration / 3600)), id: \.self) { hour in
                Divider().offset(y: CGFloat(hour) * hourHeight)
            }
            ForEach(column.slots) { slot in
                let width = column.width / CGFloat(slot.columns)
                let top = min(axisTime(slot.start, day: column.day, reference: reference), height - 44)
                let bottom = axisTime(slot.end, day: column.day, reference: reference)
                let chip = colors.chip(for: slot.event.calendar.colorHex)
                Button { open(slot.event) } label: {
                    // В узкой колонке (неделя на 7 дней) время скрываем: название важнее и занимает все строки.
                    let compact = width < 64
                    let lines = max(1, Int((max(44, bottom - top - 1) - 4) / (compact ? 12 : 15)))
                    VStack(alignment: .leading, spacing: 1) {
                        if !compact {
                            Text(CalendarStyle.time(slot.event.draft.start)).font(.caption2.monospacedDigit())
                        }
                        if compact {
                            // Слово на строку и ужатие под ширину: иначе узкая колонка рвёт слова по буквам.
                            ForEach(Array(slot.event.title.split(separator: " ").prefix(lines).enumerated()), id: \.offset) { _, word in
                                Text(String(word))
                                    .font(.system(size: 10, weight: .semibold))
                                    .lineLimit(1).minimumScaleFactor(0.5)
                            }
                        } else {
                            Text(slot.event.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(max(2, lines - 1))
                        }
                    }
                    .padding(.horizontal, compact ? 2 : 3).padding(.top, 2)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(slot.event.title), \(CalendarStyle.time(slot.event.draft.start))")
                    .frame(width: width - 2, height: max(44, bottom - top - 1), alignment: .topLeading)
                    .clipped()
                    .foregroundStyle(chip.text.color)
                    .background(chip.fill.color,
                                in: RoundedRectangle(cornerRadius: 5))
                }
                .offset(x: CGFloat(slot.column) * width + 1, y: top)
            }
        }.frame(width: column.width, height: height)
    }
}
