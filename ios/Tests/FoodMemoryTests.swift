import Foundation
import KBJUCore
import SwiftData
import Testing

@testable import KBJU

@MainActor
struct FoodMemoryTests {
    private let clock = TestClock()
    private let today = dayKey("2026-12-31")
    private let analysisID = UUID()

    private func suggestion(
        _ name: String = "Рис", kcal: Decimal = 130, grams: Decimal = 200,
        source: FoodSource = .aiEstimate, barcode: Barcode? = nil, index: Int = 0
    ) -> FoodSuggestion {
        FoodSuggestion(
            name: name, nameKo: nil, grams: grams,
            per100: Per100(kcal: kcal, proteinG: 0, carbsG: kcal / 4, fatG: 0), unit: .g,
            source: source, origin: barcode == nil ? .text : .label, barcode: barcode,
            analysisID: analysisID,
            itemIndex: index)
    }

    private func confirmed(
        _ food: FoodSuggestion, edit: (inout EntryDraft) -> Void = { _ in }
    ) -> ConfirmedFood {
        var draft = food.draft(meal: .lunch, eatenAt: clock.now)
        edit(&draft)
        return ConfirmedFood(suggestion: food, draft: draft)
    }

    @Test func confirmedFoodIsWrittenAndRemembered() throws {
        let store = try makeStore(clock)

        try store.confirm([confirmed(suggestion()), confirmed(suggestion("Кимчи", kcal: 15))])

        let entries = try store.day(today).entries
        #expect(Set(entries.map(\.name)) == ["Рис", "Кимчи"])
        #expect(entries.allSatisfy { $0.analysisID == analysisID && $0.foodID != nil })
        let known = try #require(try store.remembered(names: ["  РИС "]))
        #expect(known.food.per100.kcal == 130)
        #expect(known.food.source == .aiEstimate)
        #expect(known.grams == 200)
        #expect(try store.remembered(names: ["Гречка"]) == nil)
    }

    /// Поправил ккал один раз: дальше приложение берёт исправленное.
    @Test func correctionIsUsedNextTime() throws {
        let store = try makeStore(clock)

        try store.confirm([
            confirmed(suggestion()) {
                $0.per100.kcal = 150
                $0.grams = 180
            }
        ])

        let known = try #require(try store.remembered(names: ["рис"]))
        #expect(known.food.per100.kcal == 150)
        // Цифры теперь пользователя, а не модели.
        #expect(known.food.source == .manual)
        #expect(try store.day(today).entries.first?.source == .manual)
        #expect(known.grams == 180)
        #expect(try store.makeBackup(appVersion: "").corrections.count == 1)
    }

    /// У блюд одного «Записать» одинаковое время, а порядок в «Недавнем» прыгать не должен.
    @Test func foodsSavedTogetherHaveSteadyOrder() throws {
        let store = try makeStore(clock)
        let names = ["Рис", "Кимчи", "Борщ", "Суп", "Яйцо", "Молоко"]
        try store.confirm(names.map { confirmed(suggestion($0)) })

        #expect(try store.recentFoods(limit: 10).map(\.name) == names.sorted())
    }

    /// Ошибку заметили уже после записи.
    @Test func correctionInSavedEntryIsRemembered() throws {
        let store = try makeStore(clock)
        try store.confirm([confirmed(suggestion())])
        var draft = EntryDraft(try #require(try store.day(today).entries.first))

        draft.grams = 100
        try store.save(draft)
        #expect(try store.remembered(names: ["рис"])?.food.per100.kcal == 130)

        draft.per100.kcal = 150
        draft.source = .manual
        try store.save(draft)
        #expect(try store.remembered(names: ["рис"])?.food.per100.kcal == 150)
        #expect(try store.remembered(names: ["рис"])?.food.source == .manual)
    }

    @Test func renamedSavedEntryKeepsOldFood() throws {
        let store = try makeStore(clock)
        try store.confirm([confirmed(suggestion())])
        var draft = EntryDraft(try #require(try store.day(today).entries.first))

        draft.name = "Булгур"
        draft.per100.kcal = 340
        try store.save(draft)

        #expect(try store.remembered(names: ["рис"])?.food.per100.kcal == 130)
    }

    @Test func correctingProductKeepsPastEntries() throws {
        let store = try makeStore(clock)
        try store.confirm([confirmed(suggestion())])
        let known = try #require(try store.remembered(names: ["рис"]))

        let again = FoodSuggestion(known.food, grams: 100, origin: .recent)
        try store.confirm([confirmed(again) { $0.per100.kcal = 200 }])

        #expect(try store.day(today).entries.map(\.per100.kcal).sorted() == [130, 200])
        #expect(try store.makeBackup(appVersion: "").foods.count == 1)
        #expect(try store.remembered(names: ["рис"])?.food.per100.kcal == 200)
    }

    /// Переименовал курицу в индейку: курица в памяти должна остаться курицей.
    @Test func renamedDishIsNewFood() throws {
        let store = try makeStore(clock)
        try store.confirm([confirmed(suggestion("Курица", kcal: 165))])
        let chicken = try #require(try store.remembered(names: ["курица"]))

        let again = FoodSuggestion(chicken.food, grams: 100, origin: .photo)
        try store.confirm([
            confirmed(again) {
                $0.name = "Индейка"
                $0.per100.kcal = 135
            }
        ])

        #expect(try store.remembered(names: ["курица"])?.food.per100.kcal == 165)
        #expect(try store.remembered(names: ["индейка"])?.food.per100.kcal == 135)
    }

    @Test func removedDishIsOnlyCorrection() throws {
        let store = try makeStore(clock)

        try store.confirm([ConfirmedFood(suggestion: suggestion(), draft: nil)])

        #expect(try store.day(today).entries.isEmpty)
        #expect(try store.remembered(names: ["рис"]) == nil)
        #expect(try store.makeBackup(appVersion: "").corrections.map(\.finalJSON) == ["null"])
    }

    /// Одно блюдо с ошибкой: не записывается ничего, иначе повтор дал бы дубли.
    @Test func confirmationIsAllOrNothing() throws {
        let store = try makeStore(clock)

        #expect(throws: DiaryError.wrongGrams) {
            try store.confirm([
                confirmed(suggestion()), confirmed(suggestion("Кимчи")) { $0.grams = 0 },
            ])
        }

        let backup = try store.makeBackup(appVersion: "")
        #expect(backup.entries.isEmpty)
        #expect(backup.foods.isEmpty)
        #expect(backup.aliases.isEmpty)
    }

    /// Двойное нажатие «Записать» не создаёт вторую запись и не считается второй порцией.
    @Test func secondTapDoesNotDuplicate() throws {
        let store = try makeStore(clock)
        let food = confirmed(suggestion()) { $0.grams = 100 }

        try store.confirm([food])
        try store.confirm([food])

        let backup = try store.makeBackup(appVersion: "")
        #expect(backup.entries.count == 1)
        #expect(backup.aliases.map(\.uses) == [1])
        #expect(backup.corrections.count == 1)
    }

    @Test func scannedProductIsCachedByBarcode() throws {
        let store = try makeStore(clock)
        let product = CatalogProduct.sample

        let first = try store.cache(product)
        let second = try store.cache(product)

        #expect(first.id == second.id)
        #expect(try store.remembered(barcode: product.barcode) == second)
        #expect(try store.makeBackup(appVersion: "").foods.count == 1)
        // Отсканировать ещё не значит съесть.
        #expect(try store.recentFoods(limit: 10).isEmpty)
    }

    /// Товара в базе не было, пользователь снял этикетку. Следующий скан его найдёт.
    @Test func labelIsRememberedByBarcode() throws {
        let store = try makeStore(clock)
        let code = try #require(Barcode("96385074"))

        try store.confirm([confirmed(suggestion("Йогурт", source: .label, barcode: code))])

        #expect(try store.remembered(barcode: code)?.name == "Йогурт")
    }

    /// Два разных «Молока» с разными штрихкодами не перезаписывают друг друга.
    @Test func sameNameDifferentBarcodes() throws {
        let store = try makeStore(clock)
        let first = try #require(Barcode("96385074"))
        let second = try #require(Barcode("8801043014809"))
        try store.confirm([
            confirmed(suggestion("Молоко", kcal: 60, source: .label, barcode: first))
        ])
        try store.confirm([
            confirmed(suggestion("Молоко", kcal: 40, source: .label, barcode: second))
        ])
        try store.confirm([confirmed(suggestion("Молоко", kcal: 50, source: .manual))])

        #expect(try store.remembered(barcode: first)?.per100.kcal == 60)
        #expect(try store.remembered(barcode: second)?.per100.kcal == 40)
        #expect(try store.remembered(names: ["молоко"])?.food.per100.kcal == 50)
    }

    @Test func recentFrequentAndSearch() throws {
        let store = try makeStore(clock)
        for name in ["Рис", "Рис", "Рис с овощами", "Кимчи"] {
            clock.now += 60
            try store.confirm([confirmed(suggestion(name))])
        }

        #expect(
            try store.recentFoods(limit: 10).map(\.name) == ["Кимчи", "Рис с овощами", "Рис"])
        #expect(try store.recentFoods(limit: 1).map(\.name) == ["Кимчи"])
        #expect(try store.recentFoods(limit: 1).first?.origin == .recent)
        #expect(try store.frequentFoods(limit: 2) == ["Рис", "Кимчи"])
        #expect(try store.searchFoods("ри").map(\.name) == ["Рис", "Рис с овощами"])
        #expect(try store.searchFoods("овощ").map(\.name) == ["Рис с овощами"])
        #expect(try store.searchFoods("  ").isEmpty)
    }

    @Test func koreanNameFindsSameFoodOnce() throws {
        let store = try makeStore(clock)
        var food = suggestion("Лапша")
        food.nameKo = "신라면"

        try store.confirm([confirmed(food)])

        #expect(try store.remembered(names: ["신라면"])?.food.name == "Лапша")
        #expect(try store.recentFoods(limit: 10).count == 1)
        #expect(try store.frequentFoods(limit: 10) == ["Лапша"])
    }
}
