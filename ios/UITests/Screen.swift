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

    /// Ждёт элемент и касается его.
    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            element.waitForExistence(timeout: 10), "Нет на экране: \(element)", file: file,
            line: line)
        element.tap()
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
