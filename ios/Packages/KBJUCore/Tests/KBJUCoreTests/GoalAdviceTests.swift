import Foundation
import Testing

@testable import KBJUCore

struct GoalAdviceTests {
    private let today = day("2027-01-14")

    @Test(arguments: [
        ("70.0", "70.19", GoalAdvice.raiseKcal(by: 150)),
        ("70.0", "69.0", .raiseKcal(by: 150)),
        ("70.0", "70.2", .keep),
        ("70.0", "70.5", .keep),
        ("70.0", "70.51", .lowerKcal(by: 100)),
    ])
    func adviceDependsOnGrowth(before: String, after: String, expected: GoalAdvice) {
        let weights = week(from: "2027-01-01", kg: before) + week(from: "2027-01-08", kg: after)

        #expect(GoalAdvice.make(weights: weights, today: today, goalChangedOn: nil) == expected)
    }

    /// Средние с бесконечной дробью: рост ровно 0,2 кг не должен стать 0,1999.
    @Test func thirdsDoNotBreakTheBorder() {
        let weights =
            weights(["2027-01-01": "70.1", "2027-01-02": "70.1", "2027-01-03": "70.2"])
            + self.weights(["2027-01-08": "70.3", "2027-01-09": "70.3", "2027-01-10": "70.4"])

        #expect(GoalAdvice.make(weights: weights, today: today, goalChangedOn: nil) == .keep)
    }

    @Test func adviceOffersANewGoal() {
        #expect(GoalAdvice.raiseKcal(by: 150).suggestedKcal(from: 2600) == 2750)
        #expect(GoalAdvice.lowerKcal(by: 100).suggestedKcal(from: 2600) == 2500)
        #expect(GoalAdvice.lowerKcal(by: 100).suggestedKcal(from: 80) == nil)
        #expect(GoalAdvice.keep.suggestedKcal(from: 2600) == nil)
        #expect(GoalAdvice.tooEarly.suggestedKcal(from: 2600) == nil)
    }

    @Test func adviceSaysWhy() {
        #expect(GoalAdvice.raiseKcal(by: 150).text().contains("меньше чем на 0,2 кг"))
        #expect(GoalAdvice.lowerKcal(by: 100).text().contains("больше чем на 0,5 кг"))
        #expect(GoalAdvice.notEnoughData.text().contains("3 раза в неделю"))
    }

    @Test func threeWeighInsEachWeekAreRequired() {
        let first = week(from: "2027-01-01", kg: "70")
        let second = week(from: "2027-01-08", kg: "70.3")

        #expect(advice(first + second.prefix(2)) == .notEnoughData)
        #expect(advice(first.prefix(2) + second) == .notEnoughData)
        #expect(advice(first.prefix(3) + second.prefix(3)) == .keep)
        #expect(advice([]) == .notEnoughData)
    }

    /// 14 января: эта неделя 8–14, прошлая 1–7. 31 декабря уже не считается.
    @Test func weeksHaveExactBorders() {
        let weights =
            weights(["2026-12-31": "50", "2027-01-15": "90"])
            + week(from: "2027-01-01", kg: "70") + week(from: "2027-01-08", kg: "70.3")

        #expect(advice(weights) == .keep)
    }

    /// Цель только что поменяли: вес ещё не успел отреагировать.
    @Test func noAdviceForAWeekAfterGoalChange() {
        let weights = week(from: "2027-01-01", kg: "70") + week(from: "2027-01-08", kg: "70")

        func advice(_ changed: String) -> GoalAdvice {
            GoalAdvice.make(weights: weights, today: today, goalChangedOn: day(changed))
        }

        #expect(advice("2027-01-14") == .tooEarly)
        #expect(advice("2027-01-08") == .tooEarly)
        #expect(advice("2027-01-07") == .raiseKcal(by: 150))
    }

    private func advice(_ weights: some Sequence<WeightRecord>) -> GoalAdvice {
        GoalAdvice.make(weights: Array(weights), today: today, goalChangedOn: nil)
    }

    private func week(from start: String, kg: String) -> [WeightRecord] {
        (0..<7).map { record(day(start).adding(days: $0), kg) }
    }

    private func weights(_ values: [String: String]) -> [WeightRecord] {
        values.map { record(day($0.key), $0.value) }
    }

    private func record(_ key: DayKey, _ kg: String) -> WeightRecord {
        WeightRecord(id: UUID(), dayKey: key, kg: dec(kg), updatedAt: date("2027-01-14T00:00:00Z"))
    }
}

struct WeightRecordTests {
    @Test(arguments: [
        ("19.99", false), ("20", true), ("71.35", true), ("400", true), ("401", false),
    ])
    func weightRange(kg: String, expected: Bool) {
        #expect(WeightRecord.isValid(kg: dec(kg)) == expected)
        #expect(!WeightRecord.isValid(kg: .nan))
    }
}
