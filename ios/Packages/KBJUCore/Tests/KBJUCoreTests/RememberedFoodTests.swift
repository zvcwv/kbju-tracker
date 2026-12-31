import Foundation
import Testing

@testable import KBJUCore

/// Какой продукт остаётся в памяти после «Записать».
struct RememberedFoodTests {
    private let now = date("2027-01-01T00:00:00Z")
    private let code = barcode("96385074")

    private func food(_ name: String, kcal: Decimal, barcode: Barcode? = nil) -> FoodRecord {
        FoodRecord(
            id: UUID(), name: name, nameKo: nil, barcode: barcode?.digits, basis: .g,
            per100: per100(kcal), packageAmount: nil, source: .label, sourceRef: "ссылка",
            updatedAt: .distantPast)
    }

    private func per100(_ kcal: Decimal) -> Per100 {
        Per100(kcal: kcal, proteinG: 0, carbsG: kcal / 4, fatG: 0)
    }

    private func suggestion(
        _ name: String, kcal: Decimal, origin: EntryOrigin, barcode: Barcode? = nil
    ) -> FoodSuggestion {
        FoodSuggestion(
            name: name, nameKo: nil, grams: 100, per100: per100(kcal), unit: .ml,
            source: .aiEstimate, origin: origin, barcode: barcode, packageAmount: 500)
    }

    private func remember(
        _ suggestion: FoodSuggestion, byID: FoodRecord? = nil, byBarcode: FoodRecord? = nil,
        byName: FoodRecord? = nil
    ) -> FoodRecord {
        FoodRecord.remembered(
            suggestion.draft(meal: .lunch, eatenAt: now), suggestion: suggestion, byID: byID,
            byBarcode: byBarcode, byName: byName, now: now)
    }

    @Test func newFoodTakesDetailsFromSuggestion() {
        let result = remember(suggestion("Сок", kcal: 40, origin: .label, barcode: code))

        #expect(result.barcode == "96385074")
        #expect(result.basis == .ml)
        #expect(result.packageAmount == 500)
        #expect(result.updatedAt == now)
    }

    @Test func unchangedFoodStaysTheSame() {
        let known = food("Рис", kcal: 130)

        #expect(remember(suggestion("рис", kcal: 130, origin: .text), byID: known) == known)
        #expect(remember(suggestion("рис", kcal: 130, origin: .text), byName: known) == known)
    }

    @Test func correctedNumbersReplaceSource() {
        let known = food("Рис", kcal: 130)

        let result = remember(suggestion("Рис", kcal: 150, origin: .text), byID: known)

        #expect(result.id == known.id)
        #expect(result.per100.kcal == 150)
        #expect(result.source == .aiEstimate)
        #expect(result.sourceRef == nil)
        #expect(result.updatedAt == now)
    }

    @Test func scannedProductCanBeRenamed() {
        let known = food("Shin Ramyun", kcal: 421, barcode: code)

        let result = remember(
            suggestion("Лапша", kcal: 421, origin: .barcode, barcode: code), byBarcode: known)

        #expect(result.id == known.id)
        #expect(result.name == "Лапша")
        #expect(result.source == .label)
    }

    @Test func renamedDishBecomesNewFood() {
        let known = food("Курица", kcal: 165)

        let result = remember(suggestion("Индейка", kcal: 135, origin: .photo), byID: known)

        #expect(result.id != known.id)
        #expect(result.barcode == nil)
    }

    @Test func productWithBarcodeIsNotChangedByName() {
        let milk = food("Молоко", kcal: 60, barcode: code)

        #expect(remember(suggestion("Молоко", kcal: 50, origin: .text), byName: milk).id != milk.id)
    }

    @Test func editedNumbersBecomeManual() {
        let food = suggestion("Рис", kcal: 130, origin: .text)
        var draft = food.draft(meal: .lunch, eatenAt: now)

        #expect(ConfirmedFood(suggestion: food, draft: draft).finalDraft?.source == .aiEstimate)
        draft.per100.kcal = 150
        #expect(ConfirmedFood(suggestion: food, draft: draft).finalDraft?.source == .manual)
        #expect(ConfirmedFood(suggestion: food, draft: nil).finalDraft == nil)
    }

    /// Два блюда с оценкой модели: замена одного другим не делает цифры «Вручную».
    @Test func dishReplacedFromHistoryKeepsItsSource() {
        let guess = suggestion("Рис", kcal: 130, origin: .text)
        var known = suggestion("Булгур", kcal: 340, origin: .text)
        known.foodID = UUID()

        let result = ConfirmedFood(
            suggestion: guess, draft: known.draft(meal: .lunch, eatenAt: now))

        #expect(result.finalDraft?.source == .aiEstimate)
    }
}
