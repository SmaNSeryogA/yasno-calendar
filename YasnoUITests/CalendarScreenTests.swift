import XCTest

final class CalendarScreenTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        #if !targetEnvironment(simulator)
        throw XCTSkip("Тестовые события создаются только на симуляторе.")
        #endif
        app.launchArguments = ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launchEnvironment["YASNO_CALENDAR_UI_TEST"] = "1"
        app.launch()
    }

    func testNavigationAndSettings() {
        let tabs = app.tabBars.buttons
        XCTAssertTrue(tabs["Календарь"].waitForExistence(timeout: 15))
        for title in ["Задачи", "Отсчёты"] {
            tabs[title].tap()
            // Системный запрос доступа к «Напоминаниям» может закрыть заголовок; проверяем выбранную вкладку.
            let selected = NSPredicate(format: "isSelected == true")
            expectation(for: selected, evaluatedWith: tabs[title])
            waitForExpectations(timeout: 10)
        }
        tabs["Календарь"].tap()
        XCTAssertFalse(app.staticTexts["Общая папка"].exists)
        app.buttons["Настройки"].tap()
        XCTAssertTrue(app.navigationBars["Настройки"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Палитра"].exists)
        app.buttons["Готово"].tap()
        XCTAssertTrue(tabs["Календарь"].waitForExistence(timeout: 10))
    }

    func testLightScreens() { captureCalendar(appearance: "light") }
    func testDarkScreens() { captureCalendar(appearance: "dark") }

    private func captureCalendar(appearance: String) {
        let add = app.buttons["new-event"]
        XCTAssertTrue(add.waitForExistence(timeout: 45))
        app.buttons["День"].tap()
        seed("Созвон с командой")
        seed("Выставка", allDay: true)
        app.buttons["Вперёд"].tap()
        seed("Стоматолог")
        app.buttons["Сегодня"].tap()

        // Каждому снимку предшествует проверка содержимого выбранного режима.
        app.buttons["Месяц"].tap()
        XCTAssertTrue(app.buttons["Месяц"].isSelected)
        XCTAssertTrue(eventButton("Выставка").waitForExistence(timeout: 10))
        capture("month-" + appearance)
        eventButton("Выставка").tap()
        XCTAssertTrue(app.buttons["Изменить событие"].waitForExistence(timeout: 10))
        app.buttons["Закрыть"].tap()

        if appearance == "light" {
            app.pinch(withScale: 1.6, velocity: 1.2)
            XCTAssertTrue(app.buttons["5 дней"].waitForExistence(timeout: 10))
            app.buttons["5 дней"].tap()
            XCTAssertTrue(app.buttons["5 дней"].isSelected)
            app.buttons["3 дня"].tap()
            XCTAssertTrue(app.buttons["3 дня"].isSelected)
            app.buttons["7 дней"].tap()
            app.buttons["Сегодня"].tap()
        } else {
            app.buttons["Неделя"].tap()
        }
        XCTAssertTrue(app.buttons["7 дней"].waitForExistence(timeout: 10))
        XCTAssertTrue(eventButton("Созвон с командой").waitForExistence(timeout: 10))
        capture("week-" + appearance)

        app.buttons["День"].tap()
        XCTAssertTrue(app.buttons["День"].isSelected)
        XCTAssertTrue(eventButton("Созвон с командой").waitForExistence(timeout: 10))
        capture("day-" + appearance)

        add.tap()
        titleField.tap()
        titleField.typeText("Прогулка в парке")
        app.switches["Весь день"].tap()
        XCTAssertTrue(app.buttons["event-save"].exists)
        capture("form-" + appearance)
    }

    private var titleField: XCUIElement {
        app.descendants(matching: .any).matching(identifier: "event-title").firstMatch
    }

    private func eventButton(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    private func seed(_ title: String, allDay: Bool = false) {
        if eventButton(title).exists { return }
        app.buttons["new-event"].tap()
        XCTAssertTrue(titleField.waitForExistence(timeout: 10))
        titleField.tap()
        titleField.typeText(title)
        if allDay { app.switches["Весь день"].tap() }
        app.buttons["event-save"].tap()
        XCTAssertTrue(eventButton(title).waitForExistence(timeout: 15))
    }

    func testDeniedScreen() {
        let settings = app.buttons["Открыть настройки"]
        if !settings.waitForExistence(timeout: 4) {
            // Некоторые рантаймы сбрасывают разрешение до первого запроса.
            let request = app.buttons["Разрешить доступ к календарю"]
            XCTAssertTrue(request.waitForExistence(timeout: 10))
            request.tap()
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let deny = springboard.alerts.buttons.matching(NSPredicate(format:
                "label IN %@", ["Don’t Allow", "Don't Allow", "Не разрешать", "Запретить"])).firstMatch
            XCTAssertTrue(deny.waitForExistence(timeout: 10))
            deny.tap()
        }
        XCTAssertTrue(settings.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["new-event"].exists)
        capture("access-denied")
    }

    private func capture(_ name: String) {
        let image = XCTAttachment(data: app.screenshot().pngRepresentation, uniformTypeIdentifier: "public.png")
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }
}
