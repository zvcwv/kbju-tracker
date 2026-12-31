import Foundation
import Testing

@testable import KBJUCore

struct NutritionTests {
    private let rice = Per100(
        kcal: 130, proteinG: dec("2.7"), carbsG: dec("28.2"), fatG: dec("0.3"))

    @Test func portionScalesByGrams() {
        let portion = rice.portion(grams: 200)

        #expect(
            portion
                == Nutrition(
                    kcal: 260, proteinG: dec("5.4"), carbsG: dec("56.4"), fatG: dec("0.6")))
    }

    @Test func portionIsRoundedToHundredths() {
        let portion = rice.portion(grams: 33)

        #expect(portion.kcal == dec("42.9"))
        #expect(portion.proteinG == dec("0.89"))
        #expect(portion.carbsG == dec("9.31"))
        #expect(portion.fatG == dec("0.1"))
    }

    @Test func sumHasNoBinaryErrors() {
        let tenth = Nutrition(kcal: dec("0.1"), proteinG: dec("0.1"), carbsG: 0, fatG: 0)
        let total = Array(repeating: tenth, count: 10).reduce(.zero, +)

        #expect(total.kcal == 1)
        #expect(total.proteinG == 1)
    }

    @Test func energyFromMacros() {
        let energy = Per100.energy(proteinG: 10, carbsG: 20, fatG: 5)

        #expect(energy == 165)
    }

    @Test(arguments: [
        // По БЖУ выходит 100 ккал.
        ("100", false),
        // Отклонение ровно 20 %: ещё сходится.
        ("125", false),
        ("126", true),
        ("83.34", false),
        ("83.33", true),
        ("0", true),
    ])
    func energyMismatch(kcal: String, expected: Bool) {
        let food = Per100(kcal: dec(kcal), proteinG: 25, carbsG: 0, fatG: 0)

        #expect(food.hasEnergyMismatch == expected)
    }

    @Test func waterHasNoMismatch() {
        #expect(!Per100(kcal: 0, proteinG: 0, carbsG: 0, fatG: 0).hasEnergyMismatch)
    }

    @Test func negativeOrBrokenNumbersAreInvalid() {
        #expect(rice.isValid)
        #expect(!Per100(kcal: -1, proteinG: 0, carbsG: 0, fatG: 0).isValid)
        #expect(!Per100(kcal: 1, proteinG: 0, carbsG: .nan, fatG: 0).isValid)
        #expect(Nutrition.zero.isValid)
        #expect(!Nutrition(kcal: 1, proteinG: 0, carbsG: 0, fatG: -1).isValid)
    }

    @Test func goalNumbersAreRounded() {
        let target = Nutrition(
            kcal: dec("2600.004"), proteinG: dec("120.005"), carbsG: dec("1.999"), fatG: 70)

        #expect(
            target.roundedToHundredths
                == Nutrition(kcal: 2600, proteinG: dec("120.01"), carbsG: 2, fatG: 70))
    }
}
