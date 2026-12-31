import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct AddFlowTests {
    private let known = FoodSuggestion(
        name: "Булгур", nameKo: nil, grams: 90,
        per100: Per100(kcal: 340, proteinG: 12, carbsG: 63, fatG: 1), unit: .g, source: .label,
        origin: .recent)

    private func rice() throws -> FoodForm.Values {
        var form = FoodForm(name: "Рис", amount: "200")
        form.kcal = "130"
        return try form.checked()
    }

    @Test func manualFormLeadsToConfirmation() throws {
        let flow = AddFlow(.text, try demoDependencies())
        flow.enterManually(name: "Рис")
        #expect(flow.path == [.form(.manual(name: "Рис", amount: ""))])

        flow.submit(try rice(), for: .manual(name: "Рис", amount: ""))

        // Форма остаётся позади: можно вернуться и поправить.
        #expect(flow.path == [.form(.manual(name: "Рис", amount: "")), .confirm])
        #expect(flow.confirm?.draft.visible.map(\.food.name) == ["Рис"])
    }

    @Test func dishIsAddedEditedAndReplaced() throws {
        let flow = AddFlow(.food(known), try demoDependencies())
        #expect(flow.path.isEmpty)
        let confirm = try #require(flow.confirm)

        flow.path = [.form(.newDish)]
        flow.submit(try rice(), for: .newDish)
        // Двойное касание «Готово».
        flow.submit(try rice(), for: .newDish)
        #expect(flow.path.isEmpty)
        #expect(confirm.draft.dishes.map(\.food.name) == ["Булгур", "Рис"])

        let id = confirm.draft.dishes[1].id
        flow.path = [.form(.dish(id))]
        flow.pick(known, for: .dish(id))
        #expect(confirm.draft.dishes.map(\.food.name) == ["Булгур", "Булгур"])
        #expect(confirm.draft.dishes[1].amountText == "200")
    }
}
