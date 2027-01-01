import Foundation

/// Подсказка по весу. Только предложение: цель меняет пользователь.
public enum GoalAdvice: Sendable, Equatable {
    /// Меньше 3 взвешиваний в одной из двух недель.
    case notEnoughData
    /// Цель меняли меньше недели назад, вес ещё не успел отреагировать.
    case tooEarly
    case raiseKcal(by: Decimal)
    case keep
    case lowerKcal(by: Decimal)

    /// Пороги из docs/PRODUCT.md.
    public struct Rules: Sendable {
        public var minWeighIns = 3
        /// Рост за неделю, кг. Границы входят в «оставить».
        public var normalGrowth: ClosedRange<Decimal> = (Decimal(2) / 10)...(Decimal(5) / 10)
        public var raiseBy: Decimal = 150
        public var lowerBy: Decimal = 100

        public init() {}
    }

    /// Сравнивает средний вес за последние 7 дней вместе с сегодняшним и за 7 дней до них.
    public static func make(
        weights: [WeightRecord], today: DayKey, goalChangedOn: DayKey?, rules: Rules = Rules()
    ) -> GoalAdvice {
        let thisWeekStart = today.adding(days: -6)
        let lastWeekStart = today.adding(days: -13)

        if let goalChangedOn, goalChangedOn >= thisWeekStart { return .tooEarly }

        let thisWeek = weights.filter { $0.dayKey >= thisWeekStart && $0.dayKey <= today }
        let lastWeek = weights.filter { $0.dayKey >= lastWeekStart && $0.dayKey < thisWeekStart }
        guard thisWeek.count >= rules.minWeighIns, lastWeek.count >= rules.minWeighIns,
            let current = thisWeek.map(\.kg).average, let previous = lastWeek.map(\.kg).average
        else { return .notEnoughData }

        // Без округления рост ровно 0,2 кг мог бы стать 0,1999… из-за деления на 3.
        let growth = (current - previous).roundedToHundredths
        if growth < rules.normalGrowth.lowerBound { return .raiseKcal(by: rules.raiseBy) }
        if growth > rules.normalGrowth.upperBound { return .lowerKcal(by: rules.lowerBy) }
        return .keep
    }
}

extension GoalAdvice {
    /// Новая цель, которую предлагаем. `nil`: менять нечего.
    public func suggestedKcal(from goal: Decimal) -> Decimal? {
        switch self {
        case .raiseKcal(let amount): goal + amount
        case .lowerKcal(let amount): goal > amount ? goal - amount : nil
        case .notEnoughData, .tooEarly, .keep: nil
        }
    }

    public func text(rules: Rules = Rules()) -> String {
        switch self {
        case .notEnoughData:
            "Взвешивайся хотя бы \(rules.minWeighIns) раза в неделю. Через две недели появится "
                + "подсказка по калориям."
        case .tooEarly:
            "Цель недавно менялась. Подсказка появится, когда пройдёт неделя."
        case .raiseKcal(let amount):
            "За неделю средний вес вырос меньше чем на \(rules.normalGrowth.lowerBound.shortText) "
                + "кг. Можно добавить \(amount.wholeText) ккал."
        case .lowerKcal(let amount):
            "За неделю средний вес вырос больше чем на \(rules.normalGrowth.upperBound.shortText) "
                + "кг. Можно убрать \(amount.wholeText) ккал."
        case .keep:
            "Вес растёт в хорошем темпе. Цель менять не нужно."
        }
    }
}
