import SwiftUI

@main
struct YasnoApp: App {
    var body: some Scene {
        WindowGroup {
            TodayView()
                .reloadWidgetsOnCalendarChange()
                .environment(\.locale, CalendarStyle.russian)
                .tint(CalendarStyle.accent)
        }
    }
}
