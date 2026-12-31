import Foundation
import Testing

@testable import KBJUCore

struct LabelTests {
    private func label(
        _ basis: LabelBasis, amount: Decimal? = nil, package: Decimal? = nil,
        kcal: Decimal? = 505, protein: Decimal? = 10, carbs: Decimal? = 75, fat: Decimal? = 17
    ) -> LabelResult {
        LabelResult(
            readable: true, productName: " 신라면 ", basis: basis, unit: .g, basisAmount: amount,
            packageAmount: package, kcal: kcal, proteinG: protein, carbsG: carbs, fatG: fat)
    }

    private func food(_ reading: LabelReading) throws -> LabelFood {
        guard case .ready(let food) = reading else {
            Issue.record("Ждали готовый КБЖУ, пришло \(reading)")
            throw VisionError.badResponse
        }
        return food
    }

    @Test func per100IsTakenAsIs() throws {
        let food = try food(label(.per100, amount: 30, kcal: 421, protein: 8).reading())

        #expect(food.name == "신라면")
        #expect(food.per100?.kcal == 421)
        #expect(food.per100?.proteinG == 8)
    }

    @Test func servingIsConverted() throws {
        let food = try food(
            label(.perServing, amount: 30, kcal: 120, protein: 3, carbs: 20, fat: 3).reading())

        #expect(food.per100 == Per100(kcal: 400, proteinG: 10, carbsG: dec("66.67"), fatG: 10))
    }

    @Test func packageIsConverted() throws {
        let food = try food(label(.perPackage, package: 120).reading())

        #expect(food.per100?.kcal == dec("420.83"))
        #expect(food.per100?.proteinG == dec("8.33"))
        #expect(food.packageAmount == 120)
    }

    /// Вес порции не равен весу упаковки: подставлять один вместо другого нельзя.
    @Test func missingWeightIsAsked() {
        #expect(label(.perServing, package: 120).reading() == .needsAmount(.perServing))
        #expect(label(.perPackage).reading() == .needsAmount(.perPackage))
        #expect(label(.perPackage, amount: 0).reading() == .needsAmount(.perPackage))
    }

    @Test func unclearBasisIsAskedAndAnswerIsUsed() throws {
        let unclear = label(.unclear, package: 120)

        #expect(unclear.reading() == .needsBasis)
        let food = try food(unclear.reading(answer: LabelAnswer(basis: .perPackage, amount: 120)))
        #expect(food.per100?.kcal == dec("420.83"))
        #expect(unclear.reading(answer: LabelAnswer(basis: .per100, amount: nil)) != .needsBasis)
    }

    /// 1500 ккал на 100 г не бывает: значит, база определена неверно.
    @Test func impossibleNumbersMeanWrongBasis() {
        #expect(label(.per100, kcal: 1500).reading() == .needsBasis)
        #expect(label(.perServing, amount: 5, kcal: 505).reading() == .needsBasis)
    }

    @Test func missingFieldIsNotGuessed() throws {
        let food = try food(label(.per100, kcal: 421, protein: nil, carbs: 62).reading())

        #expect(food.per100 == nil)
        #expect(food.missing == [.protein])
        #expect(food.kcal == 421)
        #expect(food.warnings == [.labelPartlyUnreadable])
    }

    @Test func missingKcalIsCalculatedAndMarked() throws {
        let food = try food(
            label(.per100, kcal: nil, protein: 10, carbs: 20, fat: 5).reading())

        #expect(food.per100?.kcal == 165)
        #expect(food.warnings == [.kcalCalculated])
        #expect(food.missing.isEmpty)
    }

    @Test func energyMismatchIsWarning() throws {
        let food = try food(
            label(.per100, kcal: 100, protein: 10, carbs: 75, fat: 10).reading())

        #expect(food.per100 != nil)
        #expect(food.warnings == [.energyMismatch])
    }

    @Test func unreadableLabel() {
        var blurred = label(.per100)
        blurred.readable = false
        #expect(blurred.reading() == .unreadable)

        let empty = label(.per100, kcal: nil, protein: nil, carbs: nil, fat: nil)
        #expect(empty.reading() == .unreadable)
    }

    @Test func negativeNumberIsUnreadableField() throws {
        let food = try food(label(.per100, kcal: 421, protein: -8, carbs: 62).reading())

        #expect(food.missing == [.protein])
    }

    @Test func everyWarningHasText() {
        #expect(FoodWarning.allCases.allSatisfy { !$0.text.isEmpty })
    }
}
