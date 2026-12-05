import Foundation
import WidgetKit

enum CalendarWidgetKind: String, CaseIterable {
    case today = "YasnoToday"
    case next = "YasnoNext"
    case month = "YasnoMonth"
    case week = "YasnoWeek"
    case agenda = "YasnoAgenda"
    case combined = "YasnoMonthAgenda"
    case miniMonth = "YasnoMiniMonth"
    case nearest = "YasnoNearest"
    case ring = "YasnoTimeRemaining"
    case date = "YasnoDate"

    var name: LocalizedStringResource {
        switch self {
        case .today: return "Сегодня"
        case .next: return "Далее"
        case .month: return "Месяц"
        case .week: return "Неделя"
        case .agenda: return "Повестка"
        case .combined: return "Месяц + повестка"
        case .miniMonth: return "Мини-месяц"
        case .nearest: return "Ближайшие"
        case .ring: return "До события"
        case .date: return "Число и день недели"
        }
    }

    var details: LocalizedStringResource {
        switch self {
        case .today: return "Дата и ближайшие события на сегодня."
        case .next: return "Сколько времени до следующего события."
        case .month: return "Месяц с отметками событий и кнопками листания."
        case .week: return "События с понедельника по воскресенье."
        case .agenda: return "События на сегодня и завтра. Стрелки листают дни."
        case .combined: return "Календарь месяца и список событий на два дня."
        case .miniMonth: return "Прошлая, текущая и следующая недели."
        case .nearest: return "Три ближайших события, включая праздники."
        case .ring: return "Кольцо показывает, сколько осталось от последнего часа до события."
        case .date: return "Сегодняшнее число и день недели."
        }
    }

    var families: [WidgetFamily] {
        switch self {
        case .today: return [.systemSmall, .systemMedium, .accessoryRectangular]
        case .next: return [.systemSmall, .accessoryInline]
        case .week: return [.systemMedium]
        case .agenda, .month: return [.systemMedium, .systemLarge]
        case .combined: return [.systemLarge]
        case .miniMonth, .nearest: return [.accessoryRectangular]
        case .ring: return [.accessoryCircular]
        case .date: return [.accessoryCircular, .accessoryInline]
        }
    }

    var hasMonthGrid: Bool { self == .month || self == .combined }
    var needsNearest: Bool { self == .nearest || self == .next || self == .ring }
}
