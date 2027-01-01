import XCTest

/// Общее для UI-тестов: запуск поддельной сборки и снимки экрана.
@MainActor
struct Screen {
    let app = XCUIApplication()
    private let test: XCTestCase

    init(_ test: XCTestCase, demo: String) {
        self.test = test
        app.launchArguments = ["--demo=\(demo)"]
        app.launch()
    }

    func openSettings() {
        app.tabBars.buttons["Настройки"].tap()
    }

    func openToday() {
        app.tabBars.buttons["Сегодня"].tap()
    }

    func openMonth() {
        app.tabBars.buttons["Месяц"].tap()
    }

    /// Ждёт элемент и касается его.
    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            element.waitForExistence(timeout: 10), "Нет на экране: \(element)", file: file,
            line: line)
        element.tap()
    }

    /// Раскрывает «+» и выбирает способ.
    func openAdd(_ title: String, photo name: String? = nil) {
        tap(app.buttons["Добавить еду"])
        let item = app.buttons[title]
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Нет в меню: \(title)")
        if let name {
            sleep(1)
            photo(name)
        }
        item.tap()
    }

    /// Запись дня: в «Недавнем» бывает блюдо с тем же названием.
    func row(_ name: String) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS 'белок'", name)
        ).firstMatch
    }

    func type(_ text: String, into field: XCUIElement, replacing: Bool = false) {
        tap(field)
        // Старое число выделяется чуть позже касания.
        if replacing { sleep(1) }
        field.typeText(text)
    }

    func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let match = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(
            match.waitForExistence(timeout: 10), "Нет текста: \(text)", file: file, line: line)
    }

    func photo(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        test.add(attachment)
    }
}
