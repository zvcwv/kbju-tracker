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

    // MARK: Граммы

    @Test func totalFollowsAmountWhileTyping() {
        var draft = draft(food(), food("Курица", grams: 100, kcal: 165))
        #expect(draft.total.kcal == 425)

        draft.dishes[0].amountText = "100"
        #expect(draft.total.kcal == 295)

        // Поле стёрли, чтобы вписать новое число.
        draft.dishes[0].amountText = ""
        #expect(draft.total.kcal == 165)
    }

    @Test func quickButtonsChangeAmountByQuarter() {
        var dish = draft(food(grams: 210)).dishes[0]

        dish.changeAmount(byPercent: 25)
        #expect(dish.amountText == "263")
        dish.changeAmount(byPercent: -25)
        #expect(dish.amountText == "197")
    }

    @Test func quickButtonsStayInsideLimits() {
        var dish = draft(food()).dishes[0]

        dish.amountText = "1"
        dish.changeAmount(byPercent: -25)
        #expect(dish.amountText == "1")
        dish.amountText = "4900"
        dish.changeAmount(byPercent: 25)
        #expect(dish.amountText == "5000")
        dish.amountText = "abc"
        dish.changeAmount(byPercent: 25)
        #expect(dish.amountText == "abc")
    }

    @Test func guessedAmountWarningGoesAwayAfterEdit() {
        var dish = draft(food(warnings: [.gramsGuessed, .energyMismatch])).dishes[0]
        #expect(dish.warnings == [.gramsGuessed, .energyMismatch])

        dish.amountText = "150"

        #expect(dish.warnings == [.energyMismatch])
    }

    @Test(arguments: [("30", 200.0), ("210", 450), ("200", 400), ("3000", 5000)])
    func sliderCoversTwoPortions(grams: String, top: Double) {
        let dish = draft(food(grams: dec(grams))).dishes[0]

        #expect(dish.sliderRange == 5...top)
    }

    @Test func sliderMovesInStepsOfFiveGrams() {
        var dish = draft(food(grams: 210)).dishes[0]

        dish.slide(to: 187.6)
        #expect(dish.amountText == "190")
        dish.slide(to: 0)
        #expect(dish.amountText == "5")
        // Границы не уезжают вслед за пальцем.
        #expect(dish.sliderRange == 5...450)
    }

    /// 900 г вписали руками: ползунок стоит у края и вес не портит.
    @Test func sliderDoesNotChangeTypedWeight() {
        var dish = draft(food(grams: 210)).dishes[0]

        dish.amountText = "900"
        #expect(dish.sliderValue == 450)
        #expect(dish.amount == 900)
        dish.amountText = ""
        #expect(dish.sliderValue == 5)
    }

    // MARK: Правка цифр

    private func edited(_ dish: MealDraft.Dish, _ change: (inout FoodForm) -> Void) throws
        -> MealDraft.Dish
    {
        var form = dish.form
        change(&form)
        var dish = dish
        dish.apply(try form.checked())
        return dish
    }

    @Test func editedNumbersBecomeManual() throws {
        let dish = try edited(draft(food()).dishes[0]) { $0.kcal = "140" }

        #expect(dish.food.per100.kcal == 140)
        #expect(dish.food.source == .manual)
        #expect(dish.food.sourceRef == nil)
    }

    @Test func returnedNumbersReturnSource() throws {
        let changed = try edited(draft(food(source: .label)).dishes[0]) { $0.kcal = "140" }
        let returned = try edited(changed) { $0.kcal = "130" }

        #expect(returned.food.source == .label)
        #expect(returned.food.sourceRef == "ссылка")
    }

    @Test func renamingKeepsSourceButDropsKoreanName() throws {
        let dish = try edited(draft(food()).dishes[0]) {
            $0.name = "Булгур"
            $0.amount = "150"
        }

        #expect(dish.food.name == "Булгур")
        // Иначе «밥» запомнился бы как булгур.
        #expect(dish.food.nameKo == nil)
        #expect(dish.food.source == .aiEstimate)
        #expect(dish.amountText == "150")
    }

    @Test func editedNumbersAreCheckedAgain() throws {
        let dish = try edited(draft(food()).dishes[0]) { $0.kcal = "300" }

        #expect(dish.warnings == [.energyMismatch])
    }

    // MARK: Замена

    @Test func replacementKeepsAmountAndLinkToAnalysis() throws {
        let known = food(
            "Булгур", grams: 90, kcal: 340, source: .label, origin: .recent, foodID: UUID())
        var draft = draft(food())
        let id = draft.dishes[0].id

        draft.dishes[0].replace(with: known)
        let result = try draft.confirmed()[0]

        #expect(result.finalDraft?.id == id)
        #expect(result.finalDraft?.name == "Булгур")
        #expect(result.finalDraft?.grams == 200)
        #expect(result.finalDraft?.source == .label)
        #expect(result.finalDraft?.foodID == known.foodID)
        #expect(result.finalDraft?.analysisID == analysisID)
        // Что предложила модель: пойдёт в исправления.
        #expect(result.suggestion?.name == "Рис")
    }

    /// Штрихкод лапши не должен достаться рису.
    @Test func replacedScanForgetsBarcode() throws {
        var draft = draft(food("Лапша", origin: .barcode, code: barcode("96385074")))

        draft.dishes[0].replace(with: food("Рис", origin: .recent, foodID: UUID()))
        let result = try draft.confirmed()[0]

        #expect(result.suggestion?.barcode == nil)
        #expect(result.finalDraft?.origin == .recent)
    }

    // MARK: Своё блюдо

    @Test func handmadeDishHasNoSuggestion() throws {
        var draft = draft()
        let values = try FoodForm(food("Борщ", source: .manual, origin: .manual)).checked()
        draft.add(values)

        let result = try draft.confirmed()

        #expect(result.count == 1)
        #expect(result[0].suggestion == nil)
        #expect(result[0].draft?.source == .manual)
        #expect(result[0].draft?.origin == .manual)
    }

    // MARK: Правка записи

    @Test func savedEntryOpensForEditing() throws {
        let entry = try EntryRecord(
            draft: food(foodID: UUID()).draft(meal: .dinner, eatenAt: now), previous: nil,
            now: now, timeZone: .gmt)
        var draft = MealDraft(entry)
        #expect(try draft.edited() == EntryDraft(entry))

        draft.dishes[0].amountText = "50"
        draft.meal = .snack

        #expect(try draft.edited().id == entry.id)
        #expect(try draft.edited().grams == 50)
        #expect(try draft.edited().meal == .snack)
    }
}
