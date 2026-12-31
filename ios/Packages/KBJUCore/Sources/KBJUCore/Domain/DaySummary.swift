import Foundation

/// Всё, что показывает экран одного дня.
public struct DaySummary: Sendable, Equatable {
    public let day: DayKey
    public let entries: [EntryRecord]
    public let total: Nutrition
    public let goal: Nutrition

    public init(day: DayKey, entries: [EntryRecord], goal: Nutrition) {
        self.day = day
        self.entries = entries
        self.goal = goal
        total = entries.map(\.total).reduce(.zero, +)
    }

    /// Меньше нуля: съедено больше цели.
    public var remainingKcal: Decimal { goal.kcal - total.kcal }

    /// Закрыты оба кольца.
    public var isGoalReached: Bool { total.reaches(goal) }
}

extension Nutrition {
    /// Ккал и белка не меньше цели. Верхней границы нет: при наборе массы перебор не ошибка.
    func reaches(_ goal: Nutrition) -> Bool {
        kcal >= goal.kcal && proteinG >= goal.proteinG
    }
}
