import Foundation
import KBJUCore
import Testing

@testable import KBJU

/// Весь путь «анализ → подтверждение → запись → день» без сети.
@MainActor
struct FoodPathTests {
    private let clock = TestClock()
    private let today = dayKey("2026-12-31")

    @Test func textBecomesEntry() async throws {
        let store = try makeStore(clock)
        let vision = FakeVision()
        let resolver = FoodResolver(memory: store, catalog: FakeCatalog())

        let analysis = try await vision.parseText(
            "рис 200 г", frequentFoods: store.frequentFoods(limit: 15))
        let foods = try resolver.text(analysis)
        #expect(try store.day(today).entries.isEmpty)
        try confirm(foods, in: store)

        let summary = try store.day(today)
        #expect(summary.total.kcal == 260)
        #expect(summary.entries.first?.source == .aiEstimate)
        #expect(summary.entries.first?.analysisID == analysis.id)
    }

    @Test func photoWithScaleWeightBecomesEntry() async throws {
        let store = try makeStore(clock)
        let resolver = FoodResolver(memory: store, catalog: FakeCatalog())

        let analysis = Analysis(id: UUID(), result: PhotoResult.sample)
        try confirm(resolver.photo(analysis, scaleGrams: 300), in: store)

        #expect(try store.day(today).total.kcal == 390)
    }

    @Test func labelBecomesEntry() async throws {
        let store = try makeStore(clock)
        let resolver = FoodResolver(memory: store, catalog: FakeCatalog())

        guard case .ready(let label) = LabelResult.sample.reading() else {
            Issue.record("Этикетка не разобрана")
            return
        }
        let food = try #require(resolver.label(label, analysisID: UUID(), barcode: nil))
        try confirm([food], in: store)

        #expect(try store.day(today).total.kcal == Decimal(string: "505.2"))
        #expect(try store.day(today).entries.first?.source == .label)
    }

    @Test func barcodeBecomesEntryAndWorksOfflineLater() async throws {
        let store = try makeStore(clock)
        let code = CatalogProduct.sample.barcode
        let online = FoodResolver(memory: store, catalog: FakeCatalog())
        let offline = FoodResolver(memory: store, catalog: FakeCatalog(error: .offline))

        for resolver in [online, offline] {
            guard case .found(let food) = try await resolver.barcode(code) else {
                Issue.record("Товар не найден")
                return
            }
            try confirm([food], in: store)
        }

        #expect(try store.day(today).entries.count == 2)
        #expect(try store.day(today).entries.allSatisfy { $0.source == .openFoodFacts })
        #expect(try store.recentFoods(limit: 10).count == 1)
    }

    /// Лимит кончился: ручной ввод работает, и еда попадает в историю.
    @Test func manualEntryAfterLimit() async throws {
        let store = try makeStore(clock)
        let error = VisionError.dailyLimit(resetsAt: clock.now)
        await #expect(throws: error) {
            try await FakeVision(error: error).parseText("рис", frequentFoods: [])
        }

        let draft = EntryDraft(
            id: UUID(), name: "Рис", grams: 200,
            per100: Per100(kcal: 130, proteinG: 3, carbsG: 28, fatG: 0), source: .manual,
            origin: .manual, meal: .lunch, eatenAt: clock.now)
        try store.confirm([ConfirmedFood(suggestion: nil, draft: draft)])

        #expect(try store.day(today).total.kcal == 260)
        #expect(try store.recentFoods(limit: 10).map(\.name) == ["Рис"])
    }

    private func confirm(_ foods: [FoodSuggestion], in store: LocalDiaryStore) throws {
        try store.confirm(
            foods.map {
                ConfirmedFood(
                    suggestion: $0, draft: $0.draft(meal: .lunch, eatenAt: clock.now))
            })
    }
}
