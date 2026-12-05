import EventKit
import SwiftUI
import UIKit

@MainActor
struct YasnoSettingsRoot<Content: View>: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.dynamicTypeSize) private var systemTextSize
    @Environment(\.calendar) private var systemCalendar
    @StateObject private var settings = ThemeStore()
    @StateObject private var lock = AppLock()
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        let scheme = settings.mode.preferredColorScheme ?? systemScheme
        let colors = settings.palette.colors(for: scheme)
        Group {
            if settings.lockEnabled && !lock.unlocked {
                YasnoLockedView()
            } else {
                content()
                    .environment(\.calendar, settings.weekStart.apply(to: systemCalendar))
                    .environment(\.dynamicTypeSize, settings.textSize.resolve(system: systemTextSize))
                    .opacity(settings.lockEnabled && phase != .active ? 0 : 1)
                    .accessibilityHidden(settings.lockEnabled && phase != .active)
            }
        }
        .environmentObject(settings)
        .environmentObject(lock)
        .environment(\.yasnoColors, colors)
        .tint(colors.accent.color)
        .background(colors.background.color.ignoresSafeArea())
        .preferredColorScheme(settings.mode.preferredColorScheme)
        .onChange(of: phase, initial: true) { _, phase in
            if phase == .background { lock.seal() }
            if phase == .active {
                settings.refreshDigests()
                if settings.lockEnabled {
                    Task {
                        guard self.phase == .active else { return }
                        await lock.requestAutomatically()
                    }
                }
            }
        }
        .onChange(of: settings.digest) { _, _ in settings.refreshDigests() }
        .onChange(of: settings.hideDuplicateHolidays) { _, _ in settings.refreshDigests() }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            if phase == .active { settings.refreshDigests() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            if phase == .active { settings.refreshDigests() }
        }
    }
}
