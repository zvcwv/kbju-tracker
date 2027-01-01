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

    func testManualEntryAfterLimit() {
        let screen = Screen(self, demo: "limit")
        screen.see("Калории: 1627 из 2600")
        screen.openAdd("Текст и недавнее")
        screen.type("борщ 300 г", into: screen.app.textFields["Что ты съел"])
        screen.tap(screen.app.buttons["Распознать"])
        screen.see("Бесплатный лимит на сегодня кончился. Обновится завтра в 17:00.")
        screen.photo("limit")
        screen.tap(screen.app.buttons["Ввести вручную"])
        // Введённое переехало в форму.
        XCTAssertEqual(screen.app.textFields["Название"].value as? String, "борщ")
        XCTAssertEqual(screen.app.textFields["Вес"].value as? String, "300")
        screen.type("50", into: screen.app.textFields["Калории"])
        screen.photo("manual")
        screen.tap(screen.app.buttons["Дальше"])
        screen.tap(screen.app.buttons["Записать"])
        screen.see("Калории: 1777 из 2600")
    }

    func testMissingKeyLeadsToSettingsAndBack() {
        let screen = Screen(self, demo: "nokey")
        screen.openAdd("Текст и недавнее")
        screen.type("рис", into: screen.app.textFields["Что ты съел"])
        screen.tap(screen.app.buttons["Распознать"])
        screen.see("Добавь ключ Gemini в настройках")
        screen.tap(screen.app.buttons["Открыть настройки"])
        screen.see("их могут читать люди")
        screen.app.navigationBars.buttons.firstMatch.tap()
        screen.see("Добавь ключ Gemini в настройках")
        XCTAssertEqual(screen.app.textFields["Что ты съел"].value as? String, "рис")
    }

    /// Два касания: блюдо в «Недавнем» и «Записать».
    func testRecentFoodTakesTwoTaps() {
        let screen = Screen(self, demo: "day")
        let recent = screen.app.buttons
            .matching(
                NSPredicate(format: "label BEGINSWITH 'Рис, 210' AND NOT label CONTAINS 'белок'")
            )
            .firstMatch
        screen.tap(recent)
        screen.tap(screen.app.buttons["Записать"])
        screen.see("Калории: 1900 из 2600")
    }

    func testBarcodeByDigits() {
        let screen = Screen(self, demo: "empty")
        screen.photo("empty")
        screen.openAdd("Штрихкод")
        let digits = screen.app.textFields["Цифры под штрихкодом"]
        screen.type("8801043014809", into: digits)
        screen.tap(screen.app.buttons["Найти"])
        screen.see("Из базы Open Food Facts")
        screen.photo("barcode")
        screen.app.navigationBars.buttons.firstMatch.tap()

        // Верный код, но такого товара в базе нет.
        screen.tap(digits)
        digits.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 13))
        digits.typeText("8801073110502")
        screen.tap(screen.app.buttons["Найти"])
        screen.see("Этого товара нет в базе")
        screen.photo("not-found")
        screen.tap(screen.app.buttons["Сфотографировать этикетку"])
        screen.see("Сними таблицу с КБЖУ")
    }

    func testEditDeleteAndUndo() {
        let screen = Screen(self, demo: "day")
        // Обед ниже экрана, а список рисует только видимое.
        screen.reach(screen.row("Куриная грудка"))
        screen.tap(screen.row("Куриная грудка"))
        screen.type("100", into: screen.app.textFields["Вес"], replacing: true)
        screen.photo("edit")
        screen.tap(screen.app.buttons["Сохранить"])
        screen.see("Калории: 1462 из 2600")

        screen.tap(screen.row("Куриная грудка"))
        screen.tap(screen.app.buttons["Удалить запись"])
        screen.see("Калории: 1297 из 2600")
        screen.photo("undo")
        screen.tap(screen.app.buttons["Вернуть"])
        screen.see("Калории: 1462 из 2600")
    }

    func testPhotoWithScaleWeight() {
        let screen = Screen(self, demo: "empty")
        screen.openAdd("Фото еды")
        // Камеры в симуляторе нет, вместо неё нарисованная тарелка.
        screen.tap(screen.app.buttons["Пример"])
        screen.type("300", into: screen.app.textFields["Вес с весов"])
        screen.photo("photo")
        screen.tap(screen.app.buttons["Распознать"])
        screen.see("390 ккал")
        screen.tap(screen.app.buttons["Записать"])
        screen.see("Калории: 390 из 2600")
    }

    func testLabelAsksWhatItCannotRead() {
        let screen = Screen(self, demo: "label")
        screen.openAdd("Этикетка")
        screen.tap(screen.app.buttons["Пример"])
        screen.tap(screen.app.buttons["Прочитать"])
        screen.see("На что указаны цифры?")
        screen.photo("label")
        screen.tap(screen.app.buttons["На одну порцию"])
        screen.see("Сколько в одной порции?")
        screen.type("120", into: screen.app.textFields["Вес"])
        screen.tap(screen.app.buttons["Дальше"])
        screen.see("С этикетки")
        screen.tap(screen.app.buttons["Записать"])
        screen.see("Калории: 505 из 2600")
    }
}
