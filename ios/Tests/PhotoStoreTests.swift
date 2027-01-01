import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct PhotoStoreTests {
    @Test func scaleWeightIsAppliedWithoutSecondRequest() async throws {
        let vision = CountingVision()
        let store = PhotoStore(try demoDependencies(vision: vision))
        await store.use(onePhoto)

        #expect(await store.analyze()?.first?.grams == 200)
        store.scaleWeight = "300"
        #expect(await store.analyze()?.first?.grams == 300)
        #expect(await vision.requests == 1)

        // Новый снимок это новая еда.
        await store.use(onePhoto)
        _ = await store.analyze()
        #expect(await vision.requests == 2)
    }

    @Test func wrongScaleWeightIsNotSent() async throws {
        let vision = CountingVision()
        let store = PhotoStore(try demoDependencies(vision: vision))
        await store.use(onePhoto)
        store.scaleWeight = "много"

        #expect(await store.analyze() == nil)
        #expect(await vision.requests == 0)
    }

    @Test func failureKeepsPhoto() async throws {
        let store = PhotoStore(try demoDependencies(vision: FakeVision(error: .offline)))
        await store.use(onePhoto)

        #expect(await store.analyze() == nil)

        #expect(store.image != nil)
        #expect(store.state == .failed(.init(text: "Нет связи с Gemini", fix: .connection)))
    }

    @Test func photoWithoutFoodAndBrokenFileAreExplained() async throws {
        let vision = FakeVision(photo: PhotoResult(isFood: false, items: []))
        let store = PhotoStore(try demoDependencies(vision: vision))

        await store.use(Data("не картинка".utf8))
        #expect(store.state == .failed(.init(text: "Не удалось открыть снимок", fix: nil)))

        await store.use(onePhoto)
        #expect(store.state == .idle)
        #expect(await store.analyze() == nil)
        #expect(store.state == .failed(.init(text: "На снимке не видно еды", fix: nil)))
    }
}
