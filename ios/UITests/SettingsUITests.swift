import XCTest

@MainActor
final class SettingsUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testNewGoalChangesRings() {
        let screen = Screen(self, demo: "day")
        screen.photo("today")
        screen.openSettings()
        screen.tap(screen.app.buttons.containing(label("Цели")).firstMatch)
        let field = screen.app.textFields["Калории"]
        screen.tap(field)
        // Старое число выделено, новое его заменяет.
        sleep(1)
        field.typeText("3000")
        screen.photo("goal")
        screen.tap(screen.app.buttons["Сохранить"])
        screen.see("3000 ккал, белок 120 г")
        screen.openToday()
        screen.see("Калории: 1627 из 3000")
    }

    func testKeyIsSavedCheckedAndDeleted() {
        let screen = Screen(self, demo: "empty")
        screen.photo("empty")
        screen.openSettings()
        screen.see("Нет ключа")
        screen.tap(screen.app.buttons.containing(label("Распознавание")).firstMatch)
        // О приватности сказано до первого ввода ключа.
        screen.see("их могут читать люди")
        let field = screen.app.secureTextFields["Ключ Gemini"]
        screen.tap(field)
        field.typeText("demo-key-1234")
        XCTAssertEqual((field.value as? String)?.count, 13)
        screen.photo("key-input")
        screen.tap(screen.app.buttons["Сохранить и проверить"])
        screen.see("Ключ работает")
        screen.see("••••1234")
        screen.photo("key")
        screen.tap(screen.app.buttons["Удалить ключ"])
        screen.tap(screen.app.buttons["Удалить"])
        XCTAssertTrue(field.waitForExistence(timeout: 10))
    }

    private func label(_ text: String) -> NSPredicate {
        NSPredicate(format: "label CONTAINS %@", text)
    }
}
