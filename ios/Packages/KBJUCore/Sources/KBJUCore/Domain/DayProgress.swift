import Foundation

/// Доля от цели: 0,5 это половина, больше 1 это перебор. `Double`, потому что нужна рисованию.
func progress(_ value: Decimal, of goal: Decimal) -> Double {
    guard goal > 0 else { return 0 }
    return NSDecimalNumber(decimal: value / goal).doubleValue
}

/// Целые проценты вниз: 99,9 % ещё не цель.
private func percent(_ value: Decimal, of goal: Decimal) -> Int {
    guard goal > 0 else { return 0 }
    return NSDecimalNumber(decimal: rounded(value * 100 / goal, .down)).intValue
}

private func rounded(_ value: Decimal, _ mode: NSDecimalNumber.RoundingMode) -> Decimal {
    var value = value
    var result = Decimal()
    NSDecimalRound(&result, &value, 0, mode)
    return result
}

extension DaySummary {
    public var kcalProgress: Double { progress(total.kcal, of: goal.kcal) }
    public var proteinProgress: Double { progress(total.proteinG, of: goal.proteinG) }
    public var carbsProgress: Double { progress(total.carbsG, of: goal.carbsG) }
    public var fatProgress: Double { progress(total.fatG, of: goal.fatG) }

    /// Для VoiceOver: кольцо целиком словами.
    public var kcalSpoken: String {
        spoken("Калории: \(total.kcal.wholeText) из \(goal.kcal.wholeText)", total.kcal, goal.kcal)
    }

    public var proteinSpoken: String {
        spoken(
            "Белок: \(total.proteinG.wholeText) из \(goal.proteinG.wholeText) граммов",
            total.proteinG, goal.proteinG)
    }

    private func spoken(_ start: String, _ value: Decimal, _ goal: Decimal) -> String {
        let percent = percent(value, of: goal)
        return "\(start), \(percent) " + plural(percent, "процент", "процента", "процентов")
    }

    public struct MealGroup: Sendable, Equatable, Identifiable {
        public let meal: Meal
        public let entries: [EntryRecord]

        public var id: Meal { meal }
        public var total: Nutrition { entries.map(\.total).reduce(.zero, +) }
    }

    /// Приёмы пищи по порядку дня, пустых нет.
    public var meals: [MealGroup] {
        Meal.allCases.compactMap { meal in
            let entries = entries.filter { $0.meal == meal }
            return entries.isEmpty ? nil : MealGroup(meal: meal, entries: entries)
        }
    }
}

/// Что написано в центре колец. Меняется тапом.
public enum RingCenter: Sendable, CaseIterable {
    case remaining, eaten, percent

    public struct Text: Sendable, Equatable {
        public let top: String
        public let value: String
        public let bottom: String
    }

    public var next: RingCenter {
        switch self {
        case .remaining: .eaten
        case .eaten: .percent
        case .percent: .remaining
        }
    }

    public func text(for day: DaySummary) -> Text {
        switch self {
        case .remaining where day.remainingKcal > 0:
            // Вверх: «ещё 0» читалось бы как «цель есть».
            Text(
                top: "ещё", value: rounded(day.remainingKcal, .up).wholeText, bottom: "ккал")
        case .remaining:
            Text(top: "цель есть", value: "+" + (-day.remainingKcal).wholeText, bottom: "ккал")
        case .eaten:
            Text(
                top: "съедено", value: day.total.kcal.wholeText,
                bottom: "из \(day.goal.kcal.wholeText) ккал")
        case .percent:
            Text(
                top: "от цели", value: "\(KBJUCore.percent(day.total.kcal, of: day.goal.kcal)) %",
                bottom: "ккал")
        }
    }
}
