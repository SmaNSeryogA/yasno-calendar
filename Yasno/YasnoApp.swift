import SwiftUI

@main
struct YasnoApp: App {
    @UIApplicationDelegateAdaptor(YasnoNotificationDelegate.self) private var notificationDelegate

    var body: some Scene {
        WindowGroup {
            YasnoSettingsRoot {
                TodayView()
            }
            .reloadWidgetsOnCalendarChange()
        }
    }
}
