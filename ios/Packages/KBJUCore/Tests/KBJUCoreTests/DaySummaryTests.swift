import Foundation
import Testing

@testable import KBJUCore

func goal(_ from: String, kcal: Decimal, protein: Decimal = 120) -> GoalRecord {
    GoalRecord(
        id: UUID(), target: Nutrition(kcal: kcal, proteinG: protein, carbsG: 370, fatG: 70),
        validFrom: day(from), updatedAt: date("2026-12-01T00:00:00Z"))
}

func entry(_ dayText: String, kcal: Decimal, protein: Decimal = 0) -> EntryRecord {
    let amount = Per100(kcal: kcal, proteinG: protein, carbsG: 0, fatG: 0)
    let moment = date("\(dayText)T12:00:00+09:00")
    return EntryRecord(
        id: UUID(), name: "Еда", nameKo: nil, grams: 100, unit: .g, per100: amount,
        total: amount.portion(grams: 100), source: .manual, sourceRef: nil, origin: .manual,
        meal: .lunch, eatenAt: moment, dayKey: day(dayText), foodID: nil, analysisID: nil,
        createdAt: moment, updatedAt: moment, deletedAt: nil)
}

struct DaySummaryTests {
    private let target = Nutrition(kcal: 2600, proteinG: 120, carbsG: 370, fatG: 70)

    @Test func totalIsSumOfEntries() {
        let summary = DaySummary(
            day: day("2026-12-31"),
            entries: [
                entry("2026-12-31", kcal: 500, protein: 30),
                entry("2026-12-31", kcal: dec("120.5"), protein: dec("4.5")),
            ],
            goal: target)

        #expect(summary.total.kcal == dec("620.5"))
        #expect(summary.total.proteinG == dec("34.5"))
        #expect(summary.remainingKcal == dec("1979.5"))
        #expect(!summary.isGoalReached)
    }

    @Test func emptyDayIsZero() {
        let summary = DaySummary(day: day("2026-12-31"), entries: [], goal: target)

        #expect(summary.total == .zero)
        #expect(summary.remainingKcal == 2600)
    }

    @Test func goalNeedsBothKcalAndProtein() {
        func reached(_ kcal: Decimal, _ protein: Decimal) -> Bool {
            DaySummary(
                day: day("2026-12-31"),
                entries: [entry("2026-12-31", kcal: kcal, protein: protein)], goal: target
            ).isGoalReached
        }

        #expect(reached(2600, 120))
        #expect(!reached(2599, 120))
        #expect(!reached(2600, 119))
        // Перебор при наборе массы не ошибка.
        #expect(reached(3500, 200))
    }
}

struct GoalHistoryTests {
    @Test func oldDaysKeepOldGoal() {
        let goals = [goal("2027-01-10", kcal: 2750), goal("2026-12-01", kcal: 2600)]

        #expect(goals.target(on: day("2027-01-09")).kcal == 2600)
        #expect(goals.target(on: day("2027-01-10")).kcal == 2750)
        #expect(goals.target(on: day("2028-01-01")).kcal == 2750)
    }

    @Test func defaultGoalBeforeTheFirstOne() {
        let expected = Nutrition(kcal: 2600, proteinG: 120, carbsG: 370, fatG: 70)

        #expect([GoalRecord]().target(on: day("2026-12-31")) == expected)
        #expect([goal("2027-01-10", kcal: 3000)].target(on: day("2027-01-09")) == expected)
    }

    @Test func goalMustBePositive() {
        #expect(GoalRecord.isValid(GoalRecord.defaultTarget))
        #expect(!GoalRecord.isValid(Nutrition(kcal: 0, proteinG: 120, carbsG: 0, fatG: 0)))
        #expect(!GoalRecord.isValid(Nutrition(kcal: 2600, proteinG: 0, carbsG: 0, fatG: 0)))
        #expect(!GoalRecord.isValid(Nutrition(kcal: 2600, proteinG: 1, carbsG: -1, fatG: 0)))
        // Опечатка: новое число приписали к старому.
        #expect(!GoalRecord.isValid(Nutrition(kcal: 30_002_600, proteinG: 120, carbsG: 0, fatG: 0)))
        #expect(!GoalRecord.isValid(Nutrition(kcal: 2600, proteinG: 120_120, carbsG: 0, fatG: 0)))
        // Углеводы и жиры можно не отслеживать.
        #expect(GoalRecord.isValid(Nutrition(kcal: 2600, proteinG: 120, carbsG: 0, fatG: 0)))
    }
}
