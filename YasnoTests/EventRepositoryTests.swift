import EventKit
import XCTest

private final class MemoryStorage: CalendarStorage {
    let calendars = [EventCalendar(id: "work", title: "Работа", colorHex: "#BBC9DF", writable: true),
                     EventCalendar(id: "family", title: "Семья", colorHex: "#DBBFD0", writable: true),
                     EventCalendar(id: "holidays", title: "Праздники", colorHex: "#E8D8AA", writable: false)]
    var rows: [CalendarEvent] = []
    var savedSpan: EKSpan?
    var removedSpan: EKSpan?
    var failure: Error?

    func events(in interval: DateInterval) -> [CalendarEvent] { rows.filter { $0.overlaps(interval) } }

    func save(_ draft: EventDraft, original: CalendarEvent?, span: EKSpan) throws {
        if let failure { throw failure }
        savedSpan = span
        let calendar = try XCTUnwrap(calendars.first(where: { $0.id == draft.calendarID }))
        let id = original?.id ?? OccurrenceID(item: UUID().uuidString, start: draft.start, calendar: calendar.id)
        if let original { rows.removeAll { $0.id == original.id } }
        rows.append(CalendarEvent(id: id, draft: draft, calendar: calendar, modified: nil, recurring: draft.repetition != .none))
    }

    func remove(_ event: CalendarEvent, span: EKSpan) throws {
        if let failure { throw failure }
        removedSpan = span
        rows.removeAll { $0.id == event.id }
    }
}

final class EventRepositoryTests: XCTestCase {
    private let storage = MemoryStorage()
    private var repository: EventRepository { EventRepository(storage: storage) }
    private var draft: EventDraft {
        EventDraft(title: " Встреча ", start: Date(timeIntervalSince1970: 3600), end: Date(timeIntervalSince1970: 7200),
                   repetition: .weekly, alarms: [-900, -3600], location: "Офис", notes: "Взять блокнот",
                   link: "calshow:12345", calendarID: "family")
    }

    func testCreateWithSelectedCalendarRepeatAndTwoAlarms() throws {
        try repository.save(draft, original: nil, scope: .occurrence)
        let items = storage.events(in: DateInterval(start: draft.start, end: draft.end))
        XCTAssertEqual(items.count, 1)
        var normalized = draft
        normalized.title = "Встреча"
        XCTAssertEqual(items.first?.draft, normalized)
        XCTAssertEqual(items.first?.calendar.id, "family")
    }

    func testEditAndDeletePassBothSpansAndOriginalOccurrence() throws {
        for (scope, expected) in [(SeriesScope.occurrence, EKSpan.thisEvent), (.future, .futureEvents)] {
            try repository.save(draft, original: nil, scope: .occurrence)
            let original = try XCTUnwrap(storage.rows.first)
            var edit = original.draft
            edit.title = "Новая встреча"
            edit.calendarID = "work"
            edit.repetition = .monthly
            edit.alarms = []
            try repository.save(edit, original: original, scope: scope)
            XCTAssertEqual(storage.savedSpan, expected)
            XCTAssertEqual(storage.rows.count, 1)
            let updated = try XCTUnwrap(storage.rows.first)
            XCTAssertEqual(updated.draft, edit)
            XCTAssertEqual(updated.id, original.id)
            try repository.remove(updated, scope: scope)
            XCTAssertEqual(storage.removedSpan, expected)
            XCTAssertTrue(storage.rows.isEmpty)
        }
    }

    func testFormKeepsEveryFieldAfterStoreFailureAndRetriesOnce() {
        var form = EventFormState(draft: draft, original: nil)
        storage.failure = NSError(domain: "CalendarTest", code: 1)
        XCTAssertFalse(form.submit(to: repository, scope: .occurrence, hasAccess: true))
        XCTAssertNotNil(form.issue)
        XCTAssertFalse(form.saved)
        XCTAssertEqual(form.draft, draft)
        XCTAssertTrue(storage.rows.isEmpty)
        storage.failure = nil
        XCTAssertTrue(form.submit(to: repository, scope: .occurrence, hasAccess: true))
        XCTAssertNil(form.issue)
        XCTAssertFalse(form.submit(to: repository, scope: .occurrence, hasAccess: true))
        XCTAssertEqual(storage.rows.count, 1)
    }

    func testInvalidFieldsDoNotReachStore() {
        let invalid: [(inout EventDraft) -> Void] = [
            { $0.calendarID = "missing" }, { $0.calendarID = "holidays" }, { $0.title = " " },
            { $0.end = $0.start }, { $0.link = "без-схемы" }, { $0.alarms = [0, -300, -900] },
            { $0.alarms = [-900, -900] }
        ]
        for mutate in invalid {
            var input = draft
            mutate(&input)
            XCTAssertThrowsError(try repository.save(input, original: nil, scope: .occurrence))
        }
        XCTAssertNil(storage.savedSpan)
    }
}
