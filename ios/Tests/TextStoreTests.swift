import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct TextStoreTests {
    @Test func textBecomesFoods() async throws {
        let store = TextStore(try demoDependencies())
        store.text = "рис 200 г"

        let foods = await store.analyze()

        #expect(foods?.map(\.name) == ["Рис"])
        #expect(store.state == .idle)
    }

    /// Вернулся назад и нажал ещё раз: ответ уже есть, лимит не тратим.
    @Test func sameTextIsNotSentTwice() async throws {
        let vision = CountingVision()
        let store = TextStore(try demoDependencies(vision: vision))
        store.text = "рис 200 г"

        _ = await store.analyze()
        _ = await store.analyze()
        #expect(await vision.requests == 1)

        store.text = "рис 300 г"
        _ = await store.analyze()
        #expect(await vision.requests == 2)
    }

    @Test func failureKeepsText() async throws {
        let store = TextStore(try demoDependencies(vision: FakeVision(error: .noKey)))
        store.text = "рис 200 г"

        #expect(await store.analyze() == nil)

        #expect(store.text == "рис 200 г")
        #expect(
            store.state
                == .failed(.init(text: "Добавь ключ Gemini в настройках", fix: .settings)))
    }

    @Test func textWithoutFoodIsExplained() async throws {
        let vision = FakeVision(text: TextResult(items: []))
        let store = TextStore(try demoDependencies(vision: vision))
        store.text = "привет"

        #expect(await store.analyze() == nil)
        #expect(store.state == .failed(.init(text: "Не нашёл еды в этом тексте", fix: nil)))
    }

    @Test func matchesTakeAmountFromText() throws {
        let dependencies = try demoDependencies()
        try dependencies.diary.confirm([ConfirmedFood(suggestion: nil, draft: riceDraft())])
        let store = TextStore(dependencies)
        store.load()
        #expect(store.recent.map(\.name) == ["Рис"])

        store.text = "2 яйца, ри"
        #expect(store.matches.map(\.name) == ["Рис"])
        #expect(store.matches.first?.grams == 200)

        store.text = "2 яйца, рис 90 г"
        #expect(store.matches.first?.grams == 90)

        store.text = ""
        #expect(store.matches.isEmpty)
    }
}
