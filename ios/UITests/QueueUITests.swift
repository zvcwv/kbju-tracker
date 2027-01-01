import XCTest

/// Снимок без связи: отложить, увидеть на «Сегодня», проверить и записать.
@MainActor
final class QueueUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testOfflinePhotoWaitsAndCanBeDeleted() {
        let screen = Screen(self, demo: "offline")
        screen.openAdd("Фото еды")
        screen.tap(screen.app.buttons["Пример"])
        screen.reach(screen.app.buttons["Распознать"])
        screen.tap(screen.app.buttons["Распознать"])
        screen.see("Нет связи с Gemini")
        screen.photo("offline")
        let later = screen.app.buttons["Распознать, когда появится связь"]
        screen.reach(later)
        screen.tap(later)

        screen.see("Снимки в очереди")
        screen.photo("waiting")
        let photo = screen.queued("Фото еды, 19:30, Распознаю, когда появится связь")
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        // В дневник сама очередь ничего не пишет.
        screen.see("Калории: 1627 из 2600")

        screen.tap(photo)
        let delete = screen.app.buttons["Удалить снимок"]
        screen.reach(delete)
        screen.tap(delete)
        screen.tap(screen.app.buttons["Удалить"])
        XCTAssertTrue(photo.waitForNonExistence(timeout: 5))
    }

    func testReadyPhotoIsCheckedAndSaved() {
        let screen = Screen(self, demo: "queue")
        screen.photo("queue")
        screen.tap(screen.queued("Фото еды, 30 декабря, 17:30"))
        // Ответ уже есть: сразу подтверждение, вес взят с весов.
        screen.see("390 ккал")
        screen.photo("queue-confirm")
        screen.tap(screen.app.buttons["Записать"])

        let ready = screen.queued("Фото еды, 30 декабря")
        XCTAssertTrue(ready.waitForNonExistence(timeout: 5))
        // Это вчерашняя еда: сегодняшние кольца на месте, остальные снимки ждут.
        screen.see("Калории: 1627 из 2600")
        XCTAssertTrue(screen.queued("Этикетка, 17:30").exists)
    }

    /// Снимок не распознался: еду всё равно можно записать.
    func testStoppedPhotoLeadsToManualEntry() {
        let screen = Screen(self, demo: "queue")
        screen.tap(screen.queued("Фото еды, 18:30"))
        screen.see("Модель отказалась разбирать запрос")
        let manual = screen.app.buttons["Ввести вручную"]
        screen.reach(manual)
        screen.tap(manual)
        screen.type("Борщ", into: screen.app.textFields["Название"])
        screen.type("300", into: screen.app.textFields["Вес"])
        screen.type("50", into: screen.app.textFields["Калории"])
        screen.tap(screen.app.buttons["Дальше"])
        screen.tap(screen.app.buttons["Записать"])
        screen.see("Калории: 1777 из 2600")
        XCTAssertTrue(screen.queued("Фото еды, 18:30").waitForNonExistence(timeout: 5))
    }
}
