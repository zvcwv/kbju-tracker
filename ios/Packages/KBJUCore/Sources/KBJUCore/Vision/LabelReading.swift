import Foundation

/// Что получилось из этикетки. Непонятное становится вопросом, а не догадкой.
public enum LabelReading: Sendable, Equatable {
    case unreadable
    /// На что указаны цифры: 100 г, порцию или упаковку?
    case needsBasis
    /// База известна, а веса порции или упаковки нет.
    case needsAmount(LabelBasis)
    case ready(LabelFood)
}

/// Ответ пользователя на вопрос о базе.
public struct LabelAnswer: Sendable, Equatable {
    public var basis: LabelBasis
    public var amount: Decimal?

    public init(basis: LabelBasis, amount: Decimal?) {
        self.basis = basis
        self.amount = amount
    }
}

public enum Nutrient: Sendable, CaseIterable {
    case kcal, protein, carbs, fat
}

/// КБЖУ с этикетки на 100 г или 100 мл. Поле `nil`: не прочиталось, его впишет пользователь.
public struct LabelFood: Sendable, Equatable {
    public var name: String?
    public var unit: AmountUnit
    public var packageAmount: Decimal?
    public var kcal: Decimal?
    public var proteinG: Decimal?
    public var carbsG: Decimal?
    public var fatG: Decimal?
    public var warnings: [FoodWarning]

    public var missing: [Nutrient] {
        zip(Nutrient.allCases, [kcal, proteinG, carbsG, fatG])
            .filter { $0.1 == nil }.map(\.0)
    }

    /// `nil`, пока не заполнены все поля.
    public var per100: Per100? {
        guard let kcal, let proteinG, let carbsG, let fatG else { return nil }
        return Per100(kcal: kcal, proteinG: proteinG, carbsG: carbsG, fatG: fatG)
    }
}

extension LabelResult {
    /// Пересчитывает цифры на 100 г. `answer` заменяет то, что поняла модель.
    public func reading(answer: LabelAnswer? = nil) -> LabelReading {
        let values = [kcal, proteinG, carbsG, fatG].map(positive)
        guard readable, values.contains(where: { $0 != nil }) else { return .unreadable }

        let basis = answer?.basis ?? basis
        let amount: Decimal
        switch basis {
        case .unclear:
            return .needsBasis
        case .per100:
            amount = 100
        case .perServing, .perPackage:
            // Вес упаковки годится только для цифр на упаковку, порция может быть меньше.
            let known =
                answer?.amount ?? basisAmount ?? (basis == .perPackage ? packageAmount : nil)
            guard let known, !known.isNaN, known > 0 else { return .needsAmount(basis) }
            amount = known
        }

        let converted = values.map { $0.map { ($0 * 100 / amount).roundedToHundredths } }
        var food = LabelFood(
            name: cleanedName(productName), unit: unit, packageAmount: positive(packageAmount),
            kcal: converted[0], proteinG: converted[1], carbsG: converted[2], fatG: converted[3],
            warnings: [])

        // Невозможные числа почти всегда значат, что перепутана база.
        let known = Per100(
            kcal: food.kcal ?? 0, proteinG: food.proteinG ?? 0, carbsG: food.carbsG ?? 0,
            fatG: food.fatG ?? 0)
        guard known.isPlausible else { return .needsBasis }

        if food.missing == [.kcal] {
            food.kcal = Per100.energy(
                proteinG: known.proteinG, carbsG: known.carbsG, fatG: known.fatG)
            food.warnings.append(.kcalCalculated)
        }
        if !food.missing.isEmpty { food.warnings.append(.labelPartlyUnreadable) }
        if food.per100?.hasEnergyMismatch == true { food.warnings.append(.energyMismatch) }
        return .ready(food)
    }
}

extension LabelResult {
    /// Вписывает поля, которые модель не прочитала. Числа такие, как напечатаны на этикетке:
    /// на 100 г их пересчитает `reading()`. Прочитанные поля не меняются.
    public func filled(_ fields: [Nutrient: String]) throws(FoodFormError) -> LabelResult {
        var result = self
        for (nutrient, text) in fields {
            guard let value = Decimal(userText: text) else { throw .notNumber }
            let field: WritableKeyPath<LabelResult, Decimal?> =
                switch nutrient {
                case .kcal: \.kcal
                case .protein: \.proteinG
                case .carbs: \.carbsG
                case .fat: \.fatG
                }
            if positive(result[keyPath: field]) == nil { result[keyPath: field] = value }
        }
        return result
    }
}

/// Отрицательных чисел на этикетке нет: это ошибка чтения.
private func positive(_ value: Decimal?) -> Decimal? {
    value.flatMap { !$0.isNaN && $0 >= 0 ? $0 : nil }
}
