import EventKit

enum CalendarAccess {
    case request, settings, calendar

    init(_ status: EKAuthorizationStatus) {
        switch status {
        case .notDetermined, .writeOnly: self = .request
        case .fullAccess: self = .calendar
        default: self = .settings
        }
    }
}
