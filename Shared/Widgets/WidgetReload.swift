import Combine
import EventKit
import SwiftUI
import WidgetKit

extension View {
    func reloadWidgetsOnCalendarChange() -> some View {
        onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
