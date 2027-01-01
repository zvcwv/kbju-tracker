import XCTest

@MainActor
final class MonthUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func day(_ screen: Screen, _ text: String) -> XCUIElement {
        screen.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    func testMonthsAndTotals() {
        let screen = Screen(self, demo: "month")
        screen.openMonth()
        screen.see("Декабрь 2026")
        screen.see("Дней с записями")
        XCTAssertTrue(
            screen.app.buttons.matching(NSPredicate(format: "label ENDSWITH 'день в цели'"))
                .firstMatch.exists)
        sleep(1)
        screen.photo("month")
        XCTAssertFalse(screen.app.buttons["Следующий месяц"].isEnabled)

        screen.tap(screen.app.buttons["Предыдущий месяц"])
        screen.see("Ноябрь 2026")
        XCTAssertTrue(screen.app.buttons["Следующий месяц"].isEnabled)
    }

    /// Забыл записать вчерашний ужин: открыл день в календаре и добавил.
    func testFoodIsAddedToAPastDay() {
        let screen = Screen(self, demo: "day")
        screen.openMonth()
        screen.tap(day(screen, "30 декабря, записей нет"))
        screen.see("В этот день записей нет")
        screen.photo("past-empty")
        screen.openAdd("Текст и недавнее")
        screen.tap(
            screen.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Рис'")).firstMatch)
        screen.tap(screen.app.buttons["Записать"])

        XCTAssertTrue(screen.row("Рис").waitForExistence(timeout: 10))
        screen.photo("past-day")
        screen.tap(screen.app.navigationBars.buttons.firstMatch)
        XCTAssertTrue(day(screen, "30 декабря, 273 из 2600 ккал").waitForExistence(timeout: 10))
    }

    func testWeightIsRecorded() {
        let screen = Screen(self, demo: "empty")
        screen.openMonth()
        screen.app.swipeUp()
        screen.see("За 3 месяца взвешиваний нет")
        screen.tap(screen.app.buttons["Записать вес"])
        let field = screen.app.textFields.firstMatch
        screen.type("7", into: field)
        screen.tap(screen.app.buttons["Сохранить"])
        screen.see("Вес должен быть от 20 до 400 кг")
        // Поле всё ещё активно: дописываем к семёрке.
        field.typeText("0,5")
        screen.photo("weight-form")
        screen.tap(screen.app.buttons["Сохранить"])
        screen.see("70,5 кг")
    }

    /// Вес стоит на месте: подсказка открывает цель, но сама её не меняет.
    func testAdviceLeadsToTheGoal() {
        let screen = Screen(self, demo: "month")
        screen.openMonth()
        screen.app.swipeUp()
        screen.see("71 кг")
        sleep(1)
        screen.photo("weight")
        screen.tap(screen.app.buttons["Изменить цель на 2750 ккал"])
        screen.see("Действует с сегодняшнего дня")
        screen.photo("weight-goal")
        screen.tap(screen.app.buttons["Сохранить"])
        screen.see("Цель недавно менялась")
    }

    func testTableIsShared() {
        let screen = Screen(self, demo: "day")
        screen.openSettings()
        screen.tap(screen.app.buttons["Таблица для Excel (CSV)"])
        screen.see("kbju-2026-12-31")
        screen.photo("share")
    }
}
