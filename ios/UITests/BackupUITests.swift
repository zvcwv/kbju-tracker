import XCTest

/// Перенос дневника через настоящее окно «Файлы»: экспорт, пустая база, импорт.
@MainActor
final class BackupUITests: XCTestCase {
    private let fileName = "kbju-backup-2026-12-31"

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testExportThenImportIntoEmptyDiary() {
        let full = Screen(self, demo: "day")
        full.see("Калории: 1627 из 2600")
        full.openSettings()
        full.see("Экспорта ещё не было")
        full.photo("settings")
        full.tap(full.app.buttons["Экспорт в файл"])
        full.tap(full.app.buttons["DOCPicker.actionButton"])
        // Файл остался от прошлого запуска теста.
        let replace = full.app.buttons["Заменить"]
        if replace.waitForExistence(timeout: 2) { replace.tap() }
        full.see("Дневник сохранён")
        full.see("Последний экспорт сегодня")

        let empty = Screen(self, demo: "empty")
        empty.see("Калории: 0 из 2600")
        empty.openSettings()
        empty.tap(empty.app.buttons["Импорт из файла"])
        empty.photo("picker")
        let file = empty.app.cells
            .matching(NSPredicate(format: "label CONTAINS %@", fileName)).firstMatch
        empty.tap(file)
        empty.see("добавится 5")
        empty.photo("import")
        empty.tap(empty.app.buttons["Импортировать"])
        // 5 записей, 5 продуктов и 9 их названий, русских и корейских.
        empty.see("Готово: добавлено 19")
        empty.openToday()
        empty.see("Калории: 1627 из 2600")
        empty.see("Шин рамён")
    }
}
