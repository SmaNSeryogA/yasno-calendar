import Foundation

enum SnapshotFile {
    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.ru.yasno.calendar")?
            .appendingPathComponent("today.json")
    }

    static func read(at url: URL) throws -> TodaySnapshot {
        try TodaySnapshot.decode(Data(contentsOf: url))
    }

    static func remove(at url: URL) throws {
        do {
            try FileManager.default.removeItem(at: url)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            CalendarLog.missingSnapshot(error)
        }
    }
}
