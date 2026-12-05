import OSLog
import SwiftUI
import UIKit
import UserNotifications

@MainActor
struct YasnoSettingsView<About: View>: View {
    @EnvironmentObject private var settings: ThemeStore
    @EnvironmentObject private var lock: AppLock
    @Environment(\.yasnoColors) private var colors
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var askingForNotifications = false
    @State private var lockAlert = false

    private let about: () -> About
    private let logger = Logger(subsystem: "ru.yasno.calendar", category: "Settings")

    init(@ViewBuilder about: @escaping () -> About) {
        self.about = about
    }

    var body: some View {
        Form {
            Section("Оформление") {
                NavigationLink("Палитра") {
                    palettePicker
                }
                .listRowBackground(colors.surface.color)
                Picker("Режим", selection: $settings.mode) {
                    ForEach(ThemeMode.allCases) { Text($0.title).tag($0) }
                }
                .listRowBackground(colors.surface.color)
                Picker("Размер текста", selection: $settings.textSize) {
                    ForEach(CalendarTextSize.allCases) { Text($0.title).tag($0) }
                }
                .listRowBackground(colors.surface.color)
                // TODO: Add alternate app icons when the corresponding assets are ready.
            }

            Section("Календарь") {
                Picker("Начало недели", selection: $settings.weekStart) {
                    ForEach(WeekStart.allCases) { Text($0.title).tag($0) }
                }
                .listRowBackground(colors.surface.color)
                Toggle("Скрывать повторы праздников", isOn: $settings.hideDuplicateHolidays)
                    .listRowBackground(colors.surface.color)
            }

            Section {
                digestRow("Утренняя сводка", slot: .morning, time: $settings.digest.morning)
                digestRow("Вечерняя сводка", slot: .evening, time: $settings.digest.evening)
                Toggle("Сообщать о свободном дне", isOn: $settings.digest.showFreeDay)
                    .listRowBackground(colors.surface.color)
                if notificationStatus == .denied {
                    Button("Включить уведомления в настройках iPhone") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .listRowBackground(colors.surface.color)
                }
            } header: {
                Text("Сводки")
            } footer: {
                Text("Утром приходит список событий на сегодня. Вечером приходит список на завтра. Для сводок нужен полный доступ к календарям.")
                    .foregroundStyle(colors.secondaryText.color)
            }

            Section {
                Toggle("Блокировка Face ID", isOn: Binding(
                    get: { settings.lockEnabled },
                    set: setLockEnabled
                ))
                .disabled(lock.busy)
                .listRowBackground(colors.surface.color)
            } header: {
                Text("Приватность")
            } footer: {
                Text("Если Face ID не сработает, можно войти по код‑паролю iPhone.")
                    .foregroundStyle(colors.secondaryText.color)
            }

            Section {
                NavigationLink("О приложении", destination: about)
                    .listRowBackground(colors.surface.color)
            }
        }
        .scrollContentBackground(.hidden)
        .background(colors.background.color.ignoresSafeArea())
        .foregroundStyle(colors.text.color)
        .navigationTitle("Настройки")
        .task(id: phase) {
            guard phase == .active else { return }
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            if !Task.isCancelled { notificationStatus = status }
        }
        .alert("Не удалось включить блокировку", isPresented: $lockAlert) {
            Button("Закрыть", role: .cancel) {}
        } message: {
            if lock.failure == .passcodeMissing {
                Text("Сначала включите код‑пароль на iPhone.")
            } else {
                Text("Подтвердите вход, чтобы включить блокировку.")
            }
        }
    }

    private var palettePicker: some View {
        List(CalendarPalette.allCases) { palette in
            let sample = palette.colors(for: settings.mode.preferredColorScheme ?? colorScheme)
            Button {
                settings.palette = palette
            } label: {
                HStack {
                    Circle()
                        .fill(sample.accent.color)
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                    Text(palette.title).foregroundStyle(colors.text.color)
                    Spacer()
                    if settings.palette == palette {
                        Image(systemName: "checkmark")
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(settings.palette == palette ? .isSelected : [])
            .listRowBackground(colors.surface.color)
        }
        .scrollContentBackground(.hidden)
        .background(colors.background.color.ignoresSafeArea())
        .navigationTitle("Палитра")
    }

    @ViewBuilder
    private func digestRow(_ title: LocalizedStringKey, slot: DigestSlot, time: Binding<DigestTime>) -> some View {
        Toggle(title, isOn: Binding(
            get: { time.wrappedValue.enabled },
            set: { setDigestEnabled($0, slot: slot) }
        ))
        .disabled(askingForNotifications || (notificationStatus == .denied && !time.wrappedValue.enabled))
        .listRowBackground(colors.surface.color)
        if time.wrappedValue.enabled {
            DatePicker("Время сводки", selection: timeOfDay(time), displayedComponents: .hourAndMinute)
                .environment(\.calendar, Self.clockCalendar)
                .environment(\.timeZone, .gmt)
                .listRowBackground(colors.surface.color)
        }
    }

    private static var clockCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func timeOfDay(_ binding: Binding<DigestTime>) -> Binding<Date> {
        // A fixed, transition-free day lets the user pick any wall-clock time.
        Binding {
            let time = binding.wrappedValue
            let minutes = min(max(time.hour, 0), 23) * 60 + min(max(time.minute, 0), 59)
            return Date(timeIntervalSinceReferenceDate: TimeInterval(minutes * 60))
        } set: { date in
            let parts = Self.clockCalendar.dateComponents([.hour, .minute], from: date)
            var time = binding.wrappedValue
            time.hour = parts.hour ?? time.hour
            time.minute = parts.minute ?? time.minute
            binding.wrappedValue = time
        }
    }

    private func setDigestEnabled(_ enabled: Bool, slot: DigestSlot) {
        func save(_ enabled: Bool) {
            switch slot {
            case .morning: settings.digest.morning.enabled = enabled
            case .evening: settings.digest.evening.enabled = enabled
            }
        }

        if !enabled || DigestScheduler.canDeliver(notificationStatus) {
            save(enabled)
            return
        }
        guard notificationStatus == .notDetermined, !askingForNotifications else { return }
        askingForNotifications = true
        Task {
            defer { askingForNotifications = false }
            let center = UNUserNotificationCenter.current()
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound])
                notificationStatus = await center.notificationSettings().authorizationStatus
                if granted || DigestScheduler.canDeliver(notificationStatus) { save(true) }
            } catch {
                let code = (error as NSError).code
                logger.error("Could not request notification permission: \(code, privacy: .public)")
            }
        }
    }

    private func setLockEnabled(_ enabled: Bool) {
        guard enabled else {
            settings.lockEnabled = false
            lock.seal()
            return
        }
        Task {
            await lock.authenticate(enabling: true)
            if lock.unlocked {
                settings.lockEnabled = true
            } else {
                lockAlert = true
            }
        }
    }
}
