import Foundation

/// Итоги месяца для календаря.
public struct MonthSummary: Sendable, Equatable {
    public struct Day: Sendable, Equatable {
        public let day: DayKey
        public let total: Nutrition
        public let goal: Nutrition
        public let entryCount: Int

        public var isGoalReached: Bool { total.reaches(goal) }
    }

    public let month: MonthKey
    /// Все дни месяца по порядку, в том числе пустые.
    public let days: [Day]
    /// Средние по дням с записями, без сегодняшнего: он ещё не закончился.
    /// `nil`: таких дней пока нет.
    public let averageKcal: Decimal?
    public let averageProteinG: Decimal?

    public var daysLogged: Int { days.count { $0.entryCount > 0 } }
    public var daysOnGoal: Int { days.count(where: \.isGoalReached) }

    public init(month: MonthKey, entries: [EntryRecord], goals: [GoalRecord], today: DayKey) {
        let entriesByDay = Dictionary(grouping: entries, by: \.dayKey)
        let days = month.days.map { key in
            let entries = entriesByDay[key] ?? []
            return Day(
                day: key, total: entries.map(\.total).reduce(.zero, +),
                goal: goals.target(on: key), entryCount: entries.count)
        }
        let finished = days.filter { $0.entryCount > 0 && $0.day < today }

        self.month = month
        self.days = days
        averageKcal = finished.map(\.total.kcal).average?.roundedToHundredths
        averageProteinG = finished.map(\.total.proteinG).average?.roundedToHundredths
    }
}

extension Array where Element == Decimal {
    var average: Decimal? {
        isEmpty ? nil : reduce(0, +) / Decimal(count)
    }
}

extension MonthSummary.Day: Identifiable {
    public var id: DayKey { day }

    public var kcalProgress: Double { progress(total.kcal, of: goal.kcal) }
    public var proteinProgress: Double { progress(total.proteinG, of: goal.proteinG) }

    /// Клетка календаря словами для VoiceOver.
    public var spoken: String {
        guard entryCount > 0 else { return "\(day.title), записей нет" }
        let kcal = "\(total.kcal.wholeText) из \(goal.kcal.wholeText) ккал"
        let protein = "белок \(total.proteinG.wholeText) из \(goal.proteinG.wholeText) граммов"
        return "\(day.title), \(kcal), \(protein)" + (isGoalReached ? ", день в цели" : "")
    }
}
