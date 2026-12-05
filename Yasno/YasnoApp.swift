import SwiftUI

@main
struct YasnoApp: App {
    @UIApplicationDelegateAdaptor(YasnoNotificationDelegate.self) private var notificationDelegate

    var body: some Scene {
        WindowGroup {
            YasnoSettingsRoot {
                TabView {
                    TodayView()
                        .tabItem { Label("Календарь", systemImage: "calendar") }
                    NavigationStack { TasksView() }
                        .tabItem { Label("Задачи", systemImage: "checklist") }
                    NavigationStack { CountdownsView() }
                        .tabItem { Label("Отсчёты", systemImage: "hourglass") }
                }
            }
            .reloadWidgetsOnCalendarChange()
        }
    }
}
