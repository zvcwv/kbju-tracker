import XCTest

/// Проверка Apple на каждом экране: всё ли названо для VoiceOver и попадёт ли палец в кнопку.
/// Второй проход с крупным шрифтом.
///
/// Контраст и обрезанный текст смотрим глазами по снимкам: там проверка ругается на системные
/// кнопки и на всё, что лежит под стеклянной панелью вкладок.
@MainActor
final class TodayAccessibilityUITests: XCTestCase {
    func testNormalText() throws { try today(largeText: false) }
    func testLargeText() throws { try today(largeText: true) }

    private func today(largeText: Bool) throws {
        let screen = Screen(self, demo: "full", largeText: largeText)
        XCTAssertTrue(screen.app.buttons["rings"].waitForExistence(timeout: 10))
        try audit(screen, "today", largeText)
        screen.app.swipeUp()
        try audit(screen, "today-list", largeText)
        screen.tap(screen.app.buttons["Добавить еду"])
        try audit(screen, "menu", largeText)
    }
}

@MainActor
final class QueueAccessibilityUITests: XCTestCase {
    func testNormalText() throws { try queue(largeText: false) }
    func testLargeText() throws { try queue(largeText: true) }

    private func queue(largeText: Bool) throws {
        let screen = Screen(self, demo: "queue", largeText: largeText)
        let stopped = screen.queued("Фото еды, 18:30")
        screen.reach(stopped)
        try audit(screen, "queue", largeText)
        screen.tap(stopped)
        let delete = screen.app.buttons["Удалить снимок"]
        screen.reach(delete)
        XCTAssertTrue(delete.isHittable)
        try audit(screen, "queued-photo", largeText)
    }
}

@MainActor
final class AddFoodAccessibilityUITests: XCTestCase {
    func testNormalText() throws { try addFood(largeText: false) }
    func testLargeText() throws { try addFood(largeText: true) }

    private func addFood(largeText: Bool) throws {
        let screen = Screen(self, demo: "label", largeText: largeText)
        screen.openAdd("Этикетка")
        screen.tap(screen.app.buttons["Пример"])
        screen.tap(screen.app.buttons["Прочитать"])
        screen.see("На что указаны цифры?")
        try audit(screen, "label", largeText)
        screen.tap(screen.app.buttons["Закрыть"])

        screen.openAdd("Штрихкод")
        try audit(screen, "barcode", largeText)
        screen.tap(screen.app.buttons["Ввести вручную"])
        try audit(screen, "form", largeText)
        screen.tap(screen.app.navigationBars.buttons.firstMatch)
        screen.tap(screen.app.buttons["Закрыть"])

        screen.openAdd("Фото еды")
        screen.tap(screen.app.buttons["Пример"])
        try audit(screen, "photo", largeText)
        screen.reach(screen.app.buttons["Распознать"])
        screen.tap(screen.app.buttons["Распознать"])
        XCTAssertTrue(screen.app.buttons["Записать"].waitForExistence(timeout: 10))
        try audit(screen, "confirm", largeText)
    }
}

@MainActor
final class MonthAccessibilityUITests: XCTestCase {
    func testNormalText() throws { try month(largeText: false) }
    func testLargeText() throws { try month(largeText: true) }

    private func month(largeText: Bool) throws {
        let screen = Screen(self, demo: "month", largeText: largeText)
        screen.openMonth()
        screen.see("Декабрь 2026")
        try audit(screen, "month", largeText)
        let add = screen.app.buttons["Записать вес"]
        screen.reach(add)
        try audit(screen, "weight", largeText)
        screen.tap(add)
        try audit(screen, "weight-form", largeText)
        screen.tap(screen.app.buttons["Отмена"])
    }
}

@MainActor
final class SettingsAccessibilityUITests: XCTestCase {
    func testNormalText() throws { try settings(largeText: false) }
    func testLargeText() throws { try settings(largeText: true) }

    private func settings(largeText: Bool) throws {
        let screen = Screen(self, demo: "month", largeText: largeText)
        screen.openSettings()
        screen.see("Копия дневника")
        try audit(screen, "settings", largeText)
        screen.tap(
            screen.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Цели'")).firstMatch)
        try audit(screen, "goal", largeText)
        screen.tap(screen.app.navigationBars.buttons.firstMatch)
        screen.tap(
            screen.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Распознавание'"))
                .firstMatch)
        try audit(screen, "key", largeText)
    }
}

extension XCTestCase {
    @MainActor fileprivate func audit(_ screen: Screen, _ name: String, _ largeText: Bool) throws {
        // Анимация появления закончится, иначе контраст меряется на полпути.
        sleep(1)
        screen.photo("a11y-\(name)\(largeText ? "-large" : "")")
        try screen.app.performAccessibilityAudit(
            for: [.hitRegion, .sufficientElementDescription, .elementDetection, .trait])
    }
}
