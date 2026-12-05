import AppIntents
import Foundation

struct CompleteReminderIntent: AppIntent {
    static var title: LocalizedStringResource = "Отметить задачу выполненной"
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = false

    @Parameter(title: "Идентификатор задачи") var reminderID: String

    @Parameter(title: "Срок задачи") var due: Date

    init() {}

    init(reminderID: String, due: Date) {
        self.reminderID = reminderID
        self.due = due
    }

    func perform() async throws -> some IntentResult {
        try ReminderStore.complete(id: reminderID, due: due)
        return .result()
    }
}
