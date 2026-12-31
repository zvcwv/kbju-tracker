import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct LabelStoreTests {
    private func store(
        _ change: (inout LabelResult) -> Void = { _ in }, barcode: Barcode? = nil
    ) async throws -> LabelStore {
        var label = LabelResult.sample
        change(&label)
        let store = LabelStore(
            try demoDependencies(vision: FakeVision(label: label)), barcode: barcode)
        await store.use(onePhoto)
        return store
    }

    @Test func clearLabelNeedsNoQuestions() async throws {
        let code = CatalogProduct.sample.barcode
        let store = try await store(barcode: code)

        let food = await store.analyze()

        #expect(food?.per100.kcal == 421)
        #expect(food?.source == .label)
        #expect(food?.barcode == code)
        #expect(store.question == nil)
    }

    @Test func unclearBasisIsAskedThenAmount() async throws {
        let store = try await store {
            $0.basis = .unclear
            $0.basisAmount = nil
        }

        #expect(await store.analyze() == nil)
        #expect(store.question == .basis)

        #expect(store.choose(.perServing) == nil)
        #expect(store.question == .amount(.perServing))

        store.amountText = "0"
        #expect(store.answerAmount() == nil)
        #expect(store.error != nil)

        store.amountText = "200"
        #expect(store.answerAmount()?.per100.kcal == Decimal(string: "210.5"))
        #expect(store.error == nil)
    }

    @Test func missingNumbersAreAsked() async throws {
        let store = try await store { $0.fatG = nil }

        #expect(await store.analyze() == nil)
        #expect(store.question == .missing([.fat]))

        store.fields[.fat] = "жир"
        #expect(store.answerMissing() == nil)
        store.fields[.fat] = "14"
        #expect(store.answerMissing()?.per100.fatG == 14)
    }

    @Test func unreadableLabelIsExplained() async throws {
        let store = try await store { $0.readable = false }

        #expect(await store.analyze() == nil)
        #expect(
            store.state
                == .failed(.init(text: "Цифры не читаются. Сними ближе и без бликов.", fix: nil)))
    }
}
