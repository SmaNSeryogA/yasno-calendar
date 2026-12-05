import AppIntents
import WidgetKit

struct WidgetPageIntent: AppIntent {
    static var title: LocalizedStringResource = "Перелистнуть календарь"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Виджет") var kind: String
    @Parameter(title: "Дата") var target: Date

    init() {}

    init(kind: CalendarWidgetKind, target: Date) {
        self.kind = kind.rawValue
        self.target = target
    }

    func perform() async throws -> some IntentResult {
        guard let widget = CalendarWidgetKind(rawValue: kind),
              widget.hasMonthGrid || widget == .agenda else { return .result() }
        // Обе стороны читают настройки одного процесса расширения, без App Group.
        UserDefaults.standard.set(["page": target, "selectedAt": Date()], forKey: "page." + kind)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
        return .result()
    }

    static func page(for kind: CalendarWidgetKind, at date: Date, layout: WidgetCalendar) -> Date {
        guard let saved = UserDefaults.standard.dictionary(forKey: "page." + kind.rawValue),
              let page = saved["page"] as? Date, let selected = saved["selectedAt"] as? Date,
              layout.calendar.isDate(selected, inSameDayAs: date) else { return date }
        return page
    }
}
