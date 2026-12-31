import Foundation
import Testing

@testable import KBJUCore

struct FoodFormTests {
    private func form(
        amount: String = "200", basis: FoodForm.Basis = .per100, kcal: String = "130",
        protein: String = "3", carbs: String = "28", fat: String = "0"
    ) -> FoodForm {
        var form = FoodForm(name: " Рис ", amount: amount)
        form.basis = basis
        form.kcal = kcal
        form.protein = protein
        form.carbs = carbs
        form.fat = fat
        return form
    }

    @Test func numbersPer100AreTakenAsIs() throws {
        let values = try form(amount: "70,5").checked()

        #expect(values.name == "Рис")
        #expect(values.amount == Decimal(string: "70.5"))
        #expect(values.per100 == Per100(kcal: 130, proteinG: 3, carbsG: 28, fatG: 0))
        #expect(!values.isKcalCalculated)
    }

    @Test func numbersForPortionBecomePer100() throws {
        let values = try form(
            amount: "250", basis: .portion, kcal: "325", protein: "7,5", carbs: "70", fat: "0"
        ).checked()

        #expect(values.per100 == Per100(kcal: 130, proteinG: 3, carbsG: 28, fatG: 0))
    }

    @Test func missingKcalAreCalculated() throws {
        let empty = form(kcal: " ", protein: "10", carbs: "20", fat: "5")

        #expect(empty.calculatedKcal == 165)
        #expect(try empty.checked().per100.kcal == 165)
        #expect(try empty.checked().isKcalCalculated)
        #expect(form().calculatedKcal == nil)
    }

    /// Человек знает только ккал: дневник важнее полноты.
    @Test func kcalAloneAreEnough() throws {
        let values = try form(protein: "", carbs: "", fat: "").checked()

        #expect(values.per100 == Per100(kcal: 130, proteinG: 0, carbsG: 0, fatG: 0))
    }

    @Test func kcalAreNotCalculatedFromPartOfMacros() {
        let part = form(kcal: "", fat: "")

        #expect(part.calculatedKcal == nil)
        #expect(throws: FoodFormError.noNutrition) { try part.checked() }
    }

    @Test func emptyNameIsRejected() {
        var empty = form()
        empty.name = "  "

        #expect(throws: FoodFormError.emptyName) { try empty.checked() }
    }

    @Test(arguments: ["", "0", "0,001", "много", "5001"])
    func wrongAmountIsRejected(amount: String) {
        #expect(throws: FoodFormError.wrongAmount) { try form(amount: amount).checked() }
    }

    @Test func textInsteadOfNumberIsRejected() {
        #expect(throws: FoodFormError.notNumber) { try form(protein: "3г").checked() }
    }

    /// Почти всегда это цифры на порцию, записанные как «на 100 г».
    @Test func impossibleNumbersAreRejected() {
        #expect(throws: FoodFormError.impossible) { try form(kcal: "901").checked() }
        #expect(throws: FoodFormError.impossible) {
            try form(amount: "50", basis: .portion, kcal: "500").checked()
        }
    }

    @Test func formOfKnownFoodGivesTheSameFood() throws {
        let food = FoodSuggestion(
            name: "Молоко", nameKo: nil, grams: 250,
            per100: Per100(kcal: 64, proteinG: Decimal(string: "3.2") ?? 0, carbsG: 5, fatG: 4),
            unit: .ml, source: .openFoodFacts, origin: .barcode)

        let values = try FoodForm(food).checked()

        #expect(values.name == food.name)
        #expect(values.amount == food.grams)
        #expect(values.unit == .ml)
        #expect(values.per100 == food.per100)
    }
}
