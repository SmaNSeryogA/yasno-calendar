import EventKit
import SwiftUI
import UIKit

private enum CalendarSheet: Identifiable {
    case settings, new(Date), event(CalendarEvent)

    var id: String {
        switch self {
        case .settings: return "settings"
        case .new(let day): return "new-\(day)"
        case .event(let event): return "\(event.id)"
        }
    }
}

@MainActor
struct TodayView: View {
    @StateObject private var model = CalendarModel()
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var mode = CalendarMode.month
    @State private var selected = Calendar.current.startOfDay(for: Date())
    @State private var today = Calendar.current.startOfDay(for: Date())
    @State private var weekLength = 7
    @State private var sheet: CalendarSheet?
    @State private var expanded = false
    @Environment(\.calendar) private var calendar
    @Environment(\.yasnoColors) private var colors
    @EnvironmentObject private var settings: ThemeStore

    private var layout: CalendarLayout { CalendarLayout(calendar: calendar) }

    private var days: [Date] { layout.days(for: selected, mode: mode, count: weekLength) }
    private var agenda: [CalendarEvent] { model.byDay[selected] ?? [] }
    private var heading: String {
        switch mode {
        case .month: return CalendarStyle.monthTitle(selected)
        case .week: return "Неделя \(layout.calendar.component(.weekOfYear, from: days[0]))"
        case .day: return selected.formatted(.dateTime.locale(CalendarStyle.russian).day().month(.wide))
        }
    }
    private var subtitle: String {
        if mode == .week, let last = days.last {
            let format = Date.FormatStyle.dateTime.locale(CalendarStyle.russian).day().month(.abbreviated)
            return days[0].formatted(format) + " – " + last.formatted(format)
        }
        let text = selected.formatted(.dateTime.locale(CalendarStyle.russian).weekday(.wide).day().month(.wide))
        return text.prefix(1).uppercased() + text.dropFirst()  // «Суббота, 5 декабря», не «5 Декабря»
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Ясно", systemImage: "calendar").font(.headline)
                Spacer()
                if CalendarAccess(model.status) == .calendar {
                    Button {
                        selected = layout.calendar.startOfDay(for: Date())
                        if mode == .week && !days.contains(selected) { weekLength = 7 }
                    } label: {
                        Text("Сегодня").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    IconAction(label: "Новое событие", icon: "plus.circle.fill") { sheet = .new(selected) }
                        .accessibilityIdentifier("new-event")
                }
                IconAction(label: "Настройки", icon: "gearshape") { sheet = .settings }
            }
            if CalendarAccess(model.status) == .calendar {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(heading).font(.title.bold()).accessibilityAddTraits(.isHeader)
                        Text(subtitle).font(.subheadline).foregroundStyle(colors.secondaryText.color)
                    }
                    Spacer(minLength: 0)
                    IconAction(label: "Назад", icon: "chevron.left") { move(-1) }
                    IconAction(label: "Вперёд", icon: "chevron.right") { move(1) }
                }
                if mode == .week {
                    HStack(spacing: 2) {
                        ForEach([7, 5, 3], id: \.self) { count in
                            Button {
                                weekLength = count
                                if !days.contains(selected) { selected = days[0] }
                            } label: {
                                Text(count == 5 ? "5 дней" : count == 7 ? "7 дней" : "3 дня")
                                    .font(.subheadline.weight(weekLength == count ? .bold : .regular))
                                    .frame(minWidth: 64, minHeight: 44).contentShape(Rectangle())
                                    .background(weekLength == count ? colors.accent.color.opacity(0.12) : .clear, in: Capsule())
                            }
                            .accessibilityAddTraits(weekLength == count ? .isSelected : [])
                        }
                    }
                }
                Group {
                    if mode == .month { month }
                    else {
                        TimeGrid(days: days, selected: selected, events: model.byDay,
                                 select: { selected = $0 }, create: { sheet = .new($0) }, open: { sheet = .event($0) })
                    }
                }
                .simultaneousGesture(MagnificationGesture().onEnded { changeMode(mode.zoom($0)) })
                HStack(spacing: 3) {
                    ForEach(CalendarMode.allCases, id: \.self) { item in
                        Button { changeMode(item) } label: {
                            Text(item.rawValue).font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(mode == item ? colors.accent.color : .clear, in: Capsule())
                                .foregroundStyle(mode == item ? colors.onAccent.color : colors.text.color)
                        }
                        .accessibilityAddTraits(mode == item ? .isSelected : [])
                    }
                }.padding(4).calendarGlass()
            } else { accessScreen }
        }
        .padding(.horizontal, 12).padding(.bottom, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(colors.text.color)
        .background(colors.background.color.ignoresSafeArea())
        .sheet(item: $sheet) { route in
            switch route {
            case .settings:
                NavigationStack {
                    YasnoSettingsView {
                        YasnoAboutView(status: model.status, hasContainer: model.hasContainer,
                                       writtenAt: model.writtenAt, issue: model.issue)
                    }
                    .toolbar { Button("Готово") { sheet = nil } }
                }
            case .new(let day):
                EventEditor(model: model, draft: model.newDraft(on: day, calendar: calendar), original: nil) {
                    refreshCalendar()
                    sheet = nil
                }
            case .event(let event):
                EventDetails(model: model, event: event) {
                    refreshCalendar()
                    sheet = nil
                }
            }
        }
        .onChange(of: days) { _, days in
            model.load(days: days, calendar: calendar, hideDuplicateHolidays: settings.hideDuplicateHolidays)
        }
        .onChange(of: settings.hideDuplicateHolidays) { _, _ in refreshCalendar() }
        .onChange(of: calendar.firstWeekday) { _, _ in
            if mode == .week && !days.contains(selected) { selected = days[0] }
        }
        .onChange(of: model.status) { _, _ in settings.refreshDigests() }
        .onChange(of: phase, initial: true) { _, phase in
            if phase == .active { refreshDate() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).receive(on: RunLoop.main)) { _ in
            if phase == .active { refreshCalendar() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in refreshDate() }
    }

    private var month: some View {
        GeometryReader { geometry in
            let drawerHeight = expanded ? geometry.size.height : min(geometry.size.height * 0.45,
                typeSize.isAccessibilitySize ? 180 : CGFloat(agenda.isEmpty ? 105 : 60 + 54 * min(agenda.count, 2)))
            VStack(spacing: 8) {
                if !expanded {
                    ScrollView {
                        MonthGrid(days: layout.days(for: selected, mode: .month, count: 7), selected: selected, events: model.byDay,
                                  availableHeight: geometry.size.height - drawerHeight - 8,
                                  open: { sheet = .event($0) }, select: { selected = $0 }, create: { sheet = .new($0) })
                    }
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        Button { toggleAgenda() } label: {
                            VStack(spacing: 5) {
                                Capsule().fill(.secondary.opacity(0.45)).frame(width: 36, height: 4)
                                HStack {
                                    Text(selected == today ? "Сегодня" : selected.formatted(.dateTime.locale(CalendarStyle.russian).day().month(.wide)))
                                        .font(.title3.bold())
                                    Spacer()
                                    Text("\(agenda.count)").font(.subheadline.monospacedDigit()).foregroundStyle(colors.secondaryText.color)
                                    Image(systemName: expanded ? "chevron.down" : "chevron.up").font(.caption)
                                }
                            }.frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(expanded ? "Свернуть список" : "Развернуть список событий дня")
                        .simultaneousGesture(DragGesture(minimumDistance: 16).onEnded { value in
                            if abs(value.translation.height) > 20 {
                                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { expanded = value.translation.height < 0 }
                            }
                        })
                        if agenda.isEmpty {
                            Text("Событий нет").font(.subheadline).foregroundStyle(colors.secondaryText.color).padding(.vertical, 6)
                        }
                        ForEach(expanded ? agenda : Array(agenda.prefix(2))) { item in
                            AgendaRow(event: item) { sheet = .event($0) }
                        }
                    }.padding(.horizontal, 14).padding(.vertical, 7)
                }
                .frame(maxWidth: .infinity).frame(height: max(0, drawerHeight))
                .calendarGlass()
            }
        }
    }

    private var accessScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Доступ к календарю").font(.largeTitle.bold())
                if CalendarAccess(model.status) == .request {
                    Text("Разрешите полный доступ, чтобы видеть свои планы и сохранять события в календарях iPhone.")
                    Button("Разрешить доступ к календарю") {
                        Task {
                            await model.requestAccess(days: days, calendar: calendar,
                                                      hideDuplicateHolidays: settings.hideDuplicateHolidays)
                        }
                    }
                        .buttonStyle(.borderedProminent).controlSize(.large).disabled(model.requesting)
                    if model.status == .writeOnly { settingsButton }
                } else {
                    Text("Чтобы видеть и менять события, включите полный доступ к календарям для «Ясно» в настройках iPhone.")
                    settingsButton
                }
                if let issue = model.accessIssue { Text(issue).font(.footnote) }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical)
        }
    }

    private var settingsButton: some View {
        Button("Открыть настройки") {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }.buttonStyle(.borderedProminent).controlSize(.large)
    }

    private func refreshCalendar() {
        model.refresh(days: days, calendar: calendar, hideDuplicateHolidays: settings.hideDuplicateHolidays)
    }

    private func refreshDate() {
        let now = layout.calendar.startOfDay(for: Date())
        if selected == today { selected = now }
        today = now
        refreshCalendar()
    }

    private func toggleAgenda() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { expanded.toggle() }
    }

    private func changeMode(_ next: CalendarMode) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
            mode = next
            if next == .week && !days.contains(selected) { selected = days[0] }
            expanded = false
        }
    }

    private func move(_ direction: Int) {
        if mode == .month {
            selected = layout.calendar.date(byAdding: .month, value: direction, to: selected) ?? selected
        } else {
            let stride = mode == .week ? (weekLength == 3 ? 3 : 7) : 1
            selected = layout.adding(direction * stride, to: selected)
        }
    }
}
