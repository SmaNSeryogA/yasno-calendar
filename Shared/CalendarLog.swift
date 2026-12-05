import Foundation
import OSLog

enum CalendarLog {
    private static let logger = Logger(subsystem: "ru.yasno.calendar", category: "Calendar")

    static func missingSnapshot(_ error: CocoaError) {
        logger.debug("Снимка пока нет: CocoaError (\(error.code.rawValue)): \(error.localizedDescription, privacy: .private)")
    }

    static func error(_ operation: String, _ error: Error) {
        let details = error as NSError
        logger.error("\(operation, privacy: .public): \(String(reflecting: type(of: error)), privacy: .public) \(details.domain, privacy: .public) (\(details.code)): \(details.localizedDescription, privacy: .private)")
    }
}
