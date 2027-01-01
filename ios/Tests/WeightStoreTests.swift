import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct WeightStoreTests {
    @Test func savedWeightIsOnTheChart() throws {
        let dependencies = try Demo.empty.dependencies()
        let store = WeightStore(dependencies)
        store.load()
        #expect(store.trend == nil)

        #expect(store.save("70,5", on: dependencies.now()))

        #expect(store.trend?.latest.kg == Decimal(string: "70.5"))
        #expect(store.trend?.latest.dayKey == dependencies.today)
        // Один день не растягивается на весь график.
        #expect(store.chartDays.lowerBound == dayKey("2026-12-18"))
    }

    @Test(arguments: ["", "семьдесят", "7", "700"])
    func wrongWeightIsExplainedAndNotSaved(text: String) throws {
        let store = WeightStore(try Demo.empty.dependencies())

        #expect(!store.save(text, on: store.now))

        #expect(store.saveError != nil)
        store.load()
        #expect(store.trend == nil)
    }

    @Test func slowGrowthSuggestsMoreFood() throws {
        let store = WeightStore(try Demo.month.dependencies())

        store.load()

        #expect(store.advice == .raiseKcal(by: 150))
        #expect(store.suggestedKcal == 2750)
        #expect(store.trend?.changeText == "+2 кг с 3 ноября")
    }
}
