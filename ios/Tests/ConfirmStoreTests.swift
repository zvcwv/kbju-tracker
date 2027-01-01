import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct ConfirmStoreTests {
    @Test func savedFoodsAreInTheDiary() throws {
        let dependencies = try demoDependencies()
        let foods = [FoodSuggestion](repeating: food("Рис"), count: 1) + [food("Курица")]
        let store = ConfirmStore(foods, dependencies)
        #expect(store.draft.meal == .dinner)

        store.draft.dishes[1].isRemoved = true
        #expect(store.save())
        // Второе касание не создаёт второй записи.
        #expect(store.save())

        #expect(try dependencies.diary.day(dependencies.today).entries.map(\.name) == ["Рис"])
    }

    /// Сняли утром, распознали вечером: запись за утро.
    @Test func queuedPhotoIsSavedForTheTimeItWasTaken() throws {
        let dependencies = try demoDependencies()
        let photo = PendingPhoto(
            id: UUID(), kind: .photo, scaleGrams: nil,
            eatenAt: moment("2026-12-30T08:15:00+09:00"))

        let store = ConfirmStore([food("Рис")], dependencies, pending: photo)
        #expect(store.draft.meal == .breakfast)
        #expect(store.save())

        #expect(
            try dependencies.diary.day(dayKey("2026-12-30")).entries.map(\.name) == ["Рис"])
        #expect(try dependencies.diary.day(dependencies.today).entries.isEmpty)
    }

    @Test func wrongAmountIsNotSaved() throws {
        let dependencies = try demoDependencies()
        let store = ConfirmStore([food("Рис")], dependencies)
        store.draft.dishes[0].amountText = ""

        #expect(!store.save())
        #expect(store.error == "Проверь вес: Рис")
        #expect(try !dependencies.diary.hasEntries())
    }

    @Test func editedEntryIsReplaced() throws {
        let dependencies = try demoDependencies(.day)
        let day = try dependencies.diary.day(dependencies.today)
        let entry = try #require(day.entries.first)
        let store = ConfirmStore(entry, dependencies)
        store.draft.dishes[0].amountText = "100"

        #expect(store.save())

        let after = try dependencies.diary.day(dependencies.today)
        #expect(after.entries.count == day.entries.count)
        #expect(after.entries.first { $0.id == entry.id }?.grams == 100)
    }

    private func food(_ name: String) -> FoodSuggestion {
        FoodSuggestion(
            name: name, nameKo: nil, grams: 200,
            per100: Per100(kcal: 130, proteinG: 3, carbsG: 28, fatG: 1), unit: .g,
            source: .aiEstimate, origin: .text)
    }

    /// Забыл записать вчерашний ужин.
    @Test func foodForAPastDayGoesToThatDay() throws {
        let dependencies = try demoDependencies()
        let yesterday = dependencies.today.adding(days: -1)
        let food = FoodSuggestion(
            name: "Рис", nameKo: nil, grams: 200,
            per100: Per100(kcal: 130, proteinG: 3, carbsG: 28, fatG: 0), unit: .g,
            source: .manual, origin: .manual)
        let flow = AddFlow(.food(food), dependencies, day: yesterday)

        let store = try #require(flow.confirm)
        #expect(store.draft.meal == .dinner)
        #expect(store.save())

        #expect(try dependencies.diary.day(yesterday).entries.map(\.name) == ["Рис"])
        #expect(try dependencies.diary.day(dependencies.today).entries.isEmpty)
    }
}
