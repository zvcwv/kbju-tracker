import XCTest

/// Добавление еды от «+» до колец.
@MainActor
final class AddFoodUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testTextBecomesEntryAndRingGrows() {
        let screen = Screen(self, demo: "day")
        screen.see("Калории: 1627 из 2600")
        screen.openAdd("Текст и недавнее", photo: "menu")
        screen.type("рис 200 г", into: screen.app.textFields["Что ты съел"])
        screen.photo("text")
        screen.tap(screen.app.buttons["Распознать"])
        screen.see("260 ккал")
        screen.photo("confirm")
        screen.tap(screen.app.buttons["+25 %"])
        screen.see("325 ккал")
        screen.tap(screen.app.buttons["Записать"])
        screen.see("Калории: 1952 из 2600")
        screen.photo("after")
    }
}
