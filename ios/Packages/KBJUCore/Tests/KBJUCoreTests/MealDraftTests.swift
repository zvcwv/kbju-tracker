import Foundation
import Testing

@testable import KBJUCore

struct MealDraftTests {
    private let now = date("2026-12-31T12:30:00+09:00")
    private let analysisID = UUID()

    private func food(
        _ name: String = "Рис", grams: Decimal = 200, kcal: Decimal = 130,
        source: FoodSource = .aiEstimate, origin: EntryOrigin = .text, foodID: UUID? = nil,
        code: Barcode? = nil, warnings: [FoodWarning] = []
    ) -> FoodSuggestion {
        FoodSuggestion(
            name: name, nameKo: "밥", grams: grams,
            per100: Per100(kcal: kcal, proteinG: 0, carbsG: kcal / 4, fatG: 0), unit: .g,
            source: source, sourceRef: "ссылка", origin: origin, foodID: foodID, barcode: code,
            warnings: warnings, analysisID: origin == .text ? analysisID : nil)
    }

    private func draft(_ foods: FoodSuggestion...) -> MealDraft {
        MealDraft(foods, meal: .lunch, eatenAt: now)
    }

    // MARK: Убрать и вернуть

    @Test func removedDishIsNotCountedAndCanComeBack() {
        var draft = draft(food(), food("Курица", grams: 100, kcal: 165))

        draft.dishes[0].isRemoved = true
        #expect(draft.total.kcal == 165)
        #expect(draft.visible.map(\.food.name) == ["Курица"])
        #expect(draft.removed.map(\.food.name) == ["Рис"])

        draft.dishes[0].isRemoved = false
        #expect(draft.total.kcal == 425)
    }

    // MARK: Запись

    @Test func confirmedKeepsOrderAndRemovedDishes() throws {
        var draft = draft(food(), food("Курица"))
        draft.dishes[0].isRemoved = true
        draft.dishes[1].amountText = "70,5"

        let result = try draft.confirmed()

        #expect(result.map { $0.suggestion?.name } == ["Рис", "Курица"])
        #expect(result[0].draft == nil)
        #expect(result[1].draft?.grams == Decimal(string: "70.5"))
        #expect(result[1].draft?.meal == .lunch)
        #expect(result[1].draft?.eatenAt == now)
    }

    @Test func nothingIsConfirmedWithoutDishesOrAmounts() {
        var draft = draft(food())
        draft.dishes[0].amountText = "0"
        #expect(throws: MealDraftError.wrongAmount("Рис")) { try draft.confirmed() }

        draft.dishes[0].isRemoved = true
        #expect(throws: MealDraftError.noDishes) { try draft.confirmed() }
    }
}
