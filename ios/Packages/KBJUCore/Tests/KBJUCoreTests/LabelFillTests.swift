import Foundation
import Testing

@testable import KBJUCore

/// Часть цифр не прочиталась: пользователь списывает их с этикетки.
struct LabelFillTests {
    /// Цифры на порцию 50 г, жиры не прочитались.
    private var partly: LabelResult {
        LabelResult(
            readable: true, productName: "Печенье", basis: .perServing, unit: .g, basisAmount: 50,
            packageAmount: 200, kcal: 200, proteinG: 5, carbsG: 25, fatG: nil)
    }

    /// Человек вписывает то, что видит: на 100 г пересчитывает код.
    @Test func filledNumberUsesBasisOfLabel() throws {
        guard case .ready(let food) = try partly.filled([.fat: "8"]).reading() else {
            Issue.record("Этикетка не разобрана")
            return
        }

        #expect(food.per100 == Per100(kcal: 400, proteinG: 10, carbsG: 50, fatG: 16))
        #expect(food.warnings.isEmpty)
    }

    @Test(arguments: ["", "много", "-1"])
    func textInsteadOfNumberIsRejected(fat: String) {
        #expect(throws: FoodFormError.notNumber) { try partly.filled([.fat: fat]) }
    }

    @Test func numbersFromLabelAreNotReplaced() throws {
        #expect(try partly.filled([.fat: "8", .kcal: "1"]).kcal == 200)
    }
}
