import Foundation
import Testing

@testable import KBJUCore

struct DiaryCSVTests {
    @Test func rowsAreSortedAndReadable() {
        var later = entry("2026-12-31", kcal: dec("420.5"), protein: dec("8.3"))
        later.unit = .ml
        var earlier = entry("2026-12-30", kcal: 100)
        earlier.meal = .breakfast
        earlier.source = .aiEstimate

        let lines = DiaryCSV.make(entries: [later, earlier], timeZone: seoul)
            .components(separatedBy: "\r\n")

        #expect(
            lines == [
                "\u{FEFF}Дата,Время,Приём пищи,Название,Количество,Единица,"
                    + "Ккал,Белки,Жиры,Углеводы,Источник",
                "2026-12-30,12:00,Завтрак,Еда,100,г,100,0,0,0,Примерно",
                "2026-12-31,12:00,Обед,Еда,100,мл,420.5,8.3,0,0,Вручную",
                "",
            ])
    }

    @Test func specialCharactersAreQuoted() {
        var record = entry("2026-12-31", kcal: 1)
        record.name = "Суп \"том ям\", острый\nс рисом"

        let text = DiaryCSV.make(entries: [record], timeZone: seoul)

        #expect(text.contains(",\"Суп \"\"том ям\"\", острый\nс рисом\","))
    }

    @Test func deletedEntriesAreSkipped() {
        var record = entry("2026-12-31", kcal: 1)
        record.deletedAt = record.updatedAt

        #expect(!DiaryCSV.make(entries: [record], timeZone: seoul).contains("Еда"))
    }

    /// Дата берётся из записи, поэтому совпадает с днём в приложении.
    @Test func dayIsTakenFromEntry() {
        let record = entry("2026-12-31", kcal: 1)

        let text = DiaryCSV.make(entries: [record], timeZone: zone("America/Los_Angeles"))

        #expect(text.contains("2026-12-31,19:00,"))
    }

    @Test func unknownSourceIsShownAsIs() {
        #expect(FoodSource(rawValue: "mfds").title == "mfds")
        #expect(FoodSource.label.title == "С этикетки")
        #expect(FoodSource.openFoodFacts.title == "Из базы Open Food Facts")
        #expect(Meal.allCases.map(\.title) == ["Завтрак", "Обед", "Ужин", "Перекус"])
    }
}
