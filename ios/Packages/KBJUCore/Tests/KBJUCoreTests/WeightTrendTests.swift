import Foundation
import Testing

@testable import KBJUCore

struct WeightTrendTests {
    private func makeTrend(_ values: (String, String)...) -> WeightTrend? {
        WeightTrend(
            values.map {
                WeightRecord(
                    id: UUID(), dayKey: day($0.0), kg: dec($0.1),
                    updatedAt: Date(timeIntervalSince1970: 0))
            })
    }

    @Test func nothingToShowWithoutWeighIns() {
        #expect(WeightTrend([]) == nil)
    }

    @Test func oneWeighInHasNoChange() throws {
        let trend = try #require(makeTrend(("2026-12-31", "70.5")))

        #expect(trend.latest.kg == dec("70.5"))
        #expect(trend.change == nil)
        #expect(trend.changeText == nil)
    }

    @Test(arguments: [
        ("71.2", "+1,2 кг с 2 ноября"), ("69.5", "−0,5 кг с 2 ноября"), ("70", "0 кг с 2 ноября"),
    ])
    func changeIsLastMinusFirst(last: String, text: String) throws {
        // Порядок на входе не важен.
        let trend = try #require(
            makeTrend(("2026-12-31", last), ("2026-11-02", "70"), ("2026-12-01", "75")))

        #expect(trend.latest.dayKey == day("2026-12-31"))
        #expect(trend.changeText == text)
        #expect(trend.chartRange.upperBound == 76)
    }
}
