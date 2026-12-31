import Foundation

/// То, что человек печатает о блюде: поля формы как есть и их проверка.
///
/// Одна форма служит ручному вводу и правке блюда, которое нашла модель.
public struct FoodForm: Sendable, Equatable {
    /// На что указаны КБЖУ в форме.
    public enum Basis: Sendable, CaseIterable {
        case per100, portion
    }

    /// Проверенные значения, КБЖУ уже на 100 г.
    public struct Values: Sendable, Equatable {
        public var name: String
        public var amount: Decimal
        public var unit: AmountUnit
        public var per100: Per100
        /// Ккал не указали, они посчитаны по БЖУ.
        public var isKcalCalculated: Bool
    }

    public var name: String
    public var amount: String
    public var unit = AmountUnit.g
    public var basis = Basis.per100
    public var kcal = ""
    public var protein = ""
    public var carbs = ""
    public var fat = ""

    public init(name: String = "", amount: String = "") {
        self.name = name
        self.amount = amount
    }

    public init(_ food: FoodSuggestion) {
        self.init(name: food.name, amount: food.grams.shortText)
        unit = food.unit
        kcal = food.per100.kcal.shortText
        protein = food.per100.proteinG.shortText
        carbs = food.per100.carbsG.shortText
        fat = food.per100.fatG.shortText
    }

    /// Ккал по БЖУ для подсказки под полем. `nil`: ккал вписаны или БЖУ неполные.
    public var calculatedKcal: Decimal? {
        guard kcal.isBlank, let protein = Decimal(userText: protein),
            let carbs = Decimal(userText: carbs), let fat = Decimal(userText: fat)
        else { return nil }
        return Per100.energy(proteinG: protein, carbsG: carbs, fatG: fat)
    }

    /// Ккал обязательны, но их можно посчитать по полным БЖУ. Пустые БЖУ рядом с ккал это 0.
    public func checked() throws(FoodFormError) -> Values {
        guard let name = cleanedName(name) else { throw .emptyName }
        guard let amount = checkedAmount(amount) else { throw .wrongAmount }

        let macros = [protein, carbs, fat]
        guard ([kcal] + macros).allSatisfy({ $0.isBlank || Decimal(userText: $0) != nil }) else {
            throw .notNumber
        }
        guard let kcal = calculatedKcal ?? Decimal(userText: kcal) else { throw .noNutrition }

        let scale = basis == .portion ? 100 / amount : 1
        let numbers = ([kcal] + macros.map { Decimal(userText: $0) ?? 0 }).map { $0 * scale }
        let per100 = Per100(
            kcal: numbers[0], proteinG: numbers[1], carbsG: numbers[2], fatG: numbers[3]
        ).roundedToHundredths
        guard per100.isPlausible else { throw .impossible }

        return Values(
            name: name, amount: amount, unit: unit, per100: per100,
            isKcalCalculated: calculatedKcal != nil)
    }
}

public enum FoodFormError: Error, Equatable, LocalizedError {
    case emptyName, wrongAmount, notNumber, noNutrition, impossible

    public var errorDescription: String? {
        switch self {
        case .emptyName: "Впиши название"
        case .wrongAmount: "Впиши вес: больше 0 и не больше \(PortionLimits.maxAmount.wholeText)"
        case .notNumber: "В полях КБЖУ должны быть только числа"
        case .noNutrition: "Впиши калории или все три: белки, углеводы и жиры"
        case .impossible: "Столько на 100 г не бывает. Проверь, на что указаны цифры."
        }
    }
}

/// Вес из поля ввода. `nil`: не число, ноль или явная опечатка вроде 30000.
func checkedAmount(_ text: String) -> Decimal? {
    guard let amount = Decimal(userText: text)?.roundedToHundredths, amount > 0,
        amount <= PortionLimits.maxAmount
    else { return nil }
    return amount
}

extension String {
    fileprivate var isBlank: Bool { allSatisfy(\.isWhitespace) }
}
