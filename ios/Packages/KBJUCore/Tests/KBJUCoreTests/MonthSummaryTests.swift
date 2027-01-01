import Foundation
import Testing

@testable import KBJUCore

struct MonthSummaryTests {
    @Test func emptyMonthHasDaysButNoAverages() {
        let summary = MonthSummary(
            month: month("2027-02"), entries: [], goals: [], today: day("2027-03-01"))

        #expect(summary.days.count == 28)
        #expect(summary.days.allSatisfy { $0.total == .zero && $0.entryCount == 0 })
        #expect(summary.averageKcal == nil)
        #expect(summary.averageProteinG == nil)
        #expect(summary.daysLogged == 0)
        #expect(summary.daysOnGoal == 0)
    }

    @Test func leapFebruaryKeepsItsLastDay() {
        let summary = MonthSummary(
            month: month("2028-02"), entries: [entry("2028-02-29", kcal: 2000)], goals: [],
            today: day("2028-03-01"))

        #expect(summary.days.count == 29)
        #expect(summary.days.last?.total.kcal == 2000)
    }

    @Test func averageSkipsEmptyDays() {
        let summary = MonthSummary(
            month: month("2026-12"),
            entries: [
                entry("2026-12-01", kcal: 1000, protein: 50),
                entry("2026-12-01", kcal: 1000, protein: 50),
                entry("2026-12-05", kcal: 3000, protein: 151),
            ],
            goals: [], today: day("2026-12-31"))

        #expect(summary.daysLogged == 2)
        #expect(summary.averageKcal == 2500)
        #expect(summary.averageProteinG == dec("125.5"))
        #expect(summary.days[0].entryCount == 2)
    }

    /// Утром сегодня съеден только завтрак. Он не должен ронять среднее за месяц.
    @Test func todayIsNotInAverageButCountsForGoal() {
        let summary = MonthSummary(
            month: month("2026-12"),
            entries: [
                entry("2026-12-30", kcal: 2600, protein: 120),
                entry("2026-12-31", kcal: 2700, protein: 130),
            ],
            goals: [], today: day("2026-12-31"))

        #expect(summary.averageKcal == 2600)
        #expect(summary.daysLogged == 2)
        #expect(summary.daysOnGoal == 2)
    }

    @Test func eachDayUsesItsOwnGoal() {
        let summary = MonthSummary(
            month: month("2026-12"),
            entries: [
                entry("2026-12-09", kcal: 2600, protein: 120),
                entry("2026-12-10", kcal: 2600, protein: 120),
            ],
            goals: [goal("2026-12-10", kcal: 2800)], today: day("2026-12-31"))

        #expect(summary.days[8].isGoalReached)
        #expect(!summary.days[9].isGoalReached)
        #expect(summary.daysOnGoal == 1)
    }

    @Test func otherMonthsAreIgnored() {
        let summary = MonthSummary(
            month: month("2026-12"),
            entries: [entry("2026-11-30", kcal: 100), entry("2027-01-01", kcal: 100)],
            goals: [], today: day("2027-01-02"))

        #expect(summary.daysLogged == 0)
    }

    @Test func calendarCellHasRingsAndWords() {
        let days = MonthSummary(
            month: month("2026-12"),
            entries: [
                entry("2026-12-01", kcal: 1300, protein: 30),
                entry("2026-12-02", kcal: 2600, protein: 120),
            ],
            goals: [], today: day("2026-12-31")
        ).days

        #expect(days[0].kcalProgress == 0.5)
        #expect(days[0].proteinProgress == 0.25)
        #expect(days[0].spoken == "1 декабря, 1300 из 2600 ккал, белок 30 из 120 граммов")
        #expect(days[1].spoken.hasSuffix(", день в цели"))
        #expect(days[2].spoken == "3 декабря, записей нет")
    }
}
