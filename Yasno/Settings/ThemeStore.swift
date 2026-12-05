import Foundation
import OSLog
import SwiftUI

enum ThemeMode: String, CaseIterable, Identifiable {
    case automatic, light, dark

    var id: Self { self }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .automatic: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .automatic: return "Как в системе"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }
}

enum WeekStart: String, CaseIterable, Identifiable {
    case monday, sunday

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .monday: return "Понедельник"
        case .sunday: return "Воскресенье"
        }
    }

    func apply(to calendar: Calendar) -> Calendar {
        var result = calendar
        result.firstWeekday = self == .monday ? 2 : 1
        return result
    }
}

enum CalendarTextSize: String, CaseIterable, Identifiable {
    case system, large, extraLarge

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .system: return "Как в системе"
        case .large: return "Крупный"
        case .extraLarge: return "Очень крупный"
        }
    }

    func resolve(system: DynamicTypeSize) -> DynamicTypeSize {
        switch self {
        case .system: return system
        case .large: return max(system, .xLarge)
        case .extraLarge: return max(system, .xxxLarge)
        }
    }
}

@MainActor
final class ThemeStore: ObservableObject {
    private enum Key {
        static let palette = "yasno.theme.palette"
        static let mode = "yasno.theme.mode"
        static let weekStart = "yasno.calendar.weekStart"
        static let textSize = "yasno.calendar.textSize"
        static let hideDuplicates = "yasno.calendar.hideDuplicateHolidays"
        static let lock = "yasno.privacy.appLock"
        static let digest = "yasno.digest.preferences"
    }

    private let digestScheduler = DigestScheduler()
    private let defaults: UserDefaults
    private let logger = Logger(subsystem: "ru.yasno.calendar", category: "Settings")

    @Published var palette: CalendarPalette {
        didSet { defaults.set(palette.rawValue, forKey: Key.palette) }
    }
    @Published var mode: ThemeMode {
        didSet { defaults.set(mode.rawValue, forKey: Key.mode) }
    }
    @Published var weekStart: WeekStart {
        didSet { defaults.set(weekStart.rawValue, forKey: Key.weekStart) }
    }
    @Published var textSize: CalendarTextSize {
        didSet { defaults.set(textSize.rawValue, forKey: Key.textSize) }
    }
    @Published var hideDuplicateHolidays: Bool {
        didSet { defaults.set(hideDuplicateHolidays, forKey: Key.hideDuplicates) }
    }
    @Published var lockEnabled: Bool {
        didSet { defaults.set(lockEnabled, forKey: Key.lock) }
    }
    @Published var digest: DigestPreferences {
        didSet {
            do {
                defaults.set(try JSONEncoder().encode(digest), forKey: Key.digest)
            } catch {
                logger.error("Could not save digest preferences")
            }
        }
    }

    func refreshDigests() {
        let input = DigestScheduler.Input(preferences: digest, hideDuplicateHolidays: hideDuplicateHolidays)
        Task { await digestScheduler.refresh(input) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        palette = defaults.string(forKey: Key.palette).flatMap(CalendarPalette.init(rawValue:)) ?? .graphite
        mode = defaults.string(forKey: Key.mode).flatMap(ThemeMode.init(rawValue:)) ?? .automatic
        weekStart = defaults.string(forKey: Key.weekStart).flatMap(WeekStart.init(rawValue:)) ?? .monday
        textSize = defaults.string(forKey: Key.textSize).flatMap(CalendarTextSize.init(rawValue:)) ?? .system
        hideDuplicateHolidays = defaults.bool(forKey: Key.hideDuplicates)
        lockEnabled = defaults.bool(forKey: Key.lock)

        if let data = defaults.data(forKey: Key.digest) {
            do {
                digest = try JSONDecoder().decode(DigestPreferences.self, from: data)
            } catch {
                digest = DigestPreferences()
                logger.error("Could not read digest preferences")
            }
        } else {
            digest = DigestPreferences()
        }
    }
}

private struct YasnoColorsKey: EnvironmentKey {
    static let defaultValue = CalendarPalette.graphite.light
}

extension EnvironmentValues {
    var yasnoColors: PaletteColors {
        get { self[YasnoColorsKey.self] }
        set { self[YasnoColorsKey.self] = newValue }
    }
}

extension CalendarPalette {
    var title: LocalizedStringKey {
        switch self {
        case .graphite: return "Графит"
        case .sand: return "Песок"
        case .sage: return "Шалфей"
        case .night: return "Ночь"
        case .sakura: return "Сакура"
        case .ocean: return "Океан"
        case .lavender: return "Лаванда"
        case .clay: return "Глина"
        case .frost: return "Иней"
        case .pine: return "Хвоя"
        case .plum: return "Слива"
        case .honey: return "Мёд"
        }
    }
}
