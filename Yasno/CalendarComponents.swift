import SwiftUI

extension View {
    @ViewBuilder func calendarGlass() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
        } else {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
        #else
        self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        #endif
    }
}

struct IconAction: View {
    let label: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

struct AgendaRow: View {
    @Environment(\.yasnoColors) private var colors
    let event: CalendarEvent
    let open: (CalendarEvent) -> Void

    var body: some View {
        Button { open(event) } label: {
            HStack(spacing: 12) {
                Capsule().fill(colors.chip(for: event.calendar.colorHex).fill.color).frame(width: 4, height: 34)
                Text(event.draft.allDay ? "Весь день" : CalendarStyle.time(event.draft.start))
                    .font(.subheadline.monospacedDigit())
                VStack(alignment: .leading, spacing: 3) {
                    Text(event.title).font(.headline)
                    Text([event.calendar.title, event.draft.location].filter { !$0.isEmpty }.joined(separator: " · "))
                        .foregroundStyle(colors.secondaryText.color).font(.caption)
                }
                Spacer()
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MonthGrid: View {
    let days: [Date]
    let selected: Date
    let events: [Date: [CalendarEvent]]
    let availableHeight: CGFloat
    let open: (CalendarEvent) -> Void
    let select: (Date) -> Void
    let create: (Date) -> Void
    @Environment(\.calendar) private var calendar
    @Environment(\.yasnoColors) private var colors
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let minimum = typeSize.isAccessibilitySize ? CGFloat(60) : 44
        let weekHeights = (0..<6).map { week -> CGFloat in
            let dates = days[(week * 7)..<(week * 7 + 7)]
            return dates.contains(where: { !(events[$0] ?? []).isEmpty }) ? minimum + 44 : minimum
        }
        let extra = max(0, availableHeight - 32 - weekHeights.reduce(0, +)) / 6
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 0), count: 7), spacing: 0) {
            ForEach(days.prefix(7), id: \.self) { day in
                Text(day.formatted(.dateTime.locale(CalendarStyle.russian).weekday(.abbreviated)).capitalized)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(colors.secondaryText.color)
                    .padding(.vertical, 5)
            }
            ForEach(days.indices, id: \.self) { index in
                cell(days[index], rowHeight: weekHeights[index / 7] + extra)
            }
        }
        .background(colors.surface.color, in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func cell(_ day: Date, rowHeight: CGFloat) -> some View {
        let today = calendar.isDateInToday(day)
        let chosen = calendar.isDate(day, inSameDayAs: selected)
        let current = calendar.isDate(day, equalTo: selected, toGranularity: .month)
        let weekend = calendar.isDateInWeekend(day)
        let items = events[day] ?? []
        let visible = max(1, Int((rowHeight - 44) / 44))
        let label = day.formatted(.dateTime.locale(CalendarStyle.russian).weekday(.wide).day().month(.wide))
        return VStack(spacing: 0) {
            Button { select(day) } label: {
                HStack(spacing: 1) {
                    Text(day.formatted(.dateTime.day()))
                        .font(.subheadline.weight(chosen || today ? .bold : .medium))
                        .foregroundStyle(today ? colors.onAccent.color : (current && !weekend ? colors.text.color : colors.secondaryText.color))
                        .padding(4)
                        .background { if today { Circle().fill(colors.accent.color) } }
                        .overlay { if chosen && !today { Circle().strokeBorder(colors.accent.color) } }
                    if items.count > visible {
                        Text("+\(items.count - visible)").font(.caption2).foregroundStyle(colors.secondaryText.color)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: items.isEmpty ? rowHeight : 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(label)
            .accessibilityValue("Событий: \(items.count)")
            .accessibilityAction(named: Text("Создать событие")) { create(day) }
            ForEach(items.prefix(visible)) { event in
                let chip = colors.chip(for: event.calendar.colorHex)
                Button { open(event) } label: {
                    Text(event.title).font(.caption2).lineLimit(2)
                        .padding(.horizontal, 2).frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(chip.text.color)
                        .background(chip.fill.color, in: RoundedRectangle(cornerRadius: 3))
                        .padding(.horizontal, 2)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .top)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("\(event.title), \(label)")
            }
            Spacer(minLength: 0)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity).frame(height: rowHeight)
        .clipped()
        .background(weekend ? colors.accent.color.opacity(0.07) : .clear)
        .overlay(alignment: .top) { Divider() }
        .contentShape(Rectangle())
        .highPriorityGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in create(day) })
    }
}
