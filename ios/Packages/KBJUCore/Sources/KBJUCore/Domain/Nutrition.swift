import Foundation

/// КБЖУ на 100 г или 100 мл. Отдельный тип, чтобы не сложить его по ошибке с порцией.
public struct Per100: Codable, Sendable, Equatable {
    public var kcal: Decimal
    public var proteinG: Decimal
    public var carbsG: Decimal
    public var fatG: Decimal

    public init(kcal: Decimal, proteinG: Decimal, carbsG: Decimal, fatG: Decimal) {
        self.kcal = kcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
    }

    public func portion(grams: Decimal) -> Nutrition {
        Nutrition(
            kcal: (kcal * grams / 100).roundedToHundredths,
            proteinG: (proteinG * grams / 100).roundedToHundredths,
            carbsG: (carbsG * grams / 100).roundedToHundredths,
            fatG: (fatG * grams / 100).roundedToHundredths
        )
    }

    /// Калории по белкам, углеводам и жирам. Нужны, когда ккал не указаны, и для проверки.
    public static func energy(proteinG: Decimal, carbsG: Decimal, fatG: Decimal) -> Decimal {
        4 * proteinG + 4 * carbsG + 9 * fatG
    }

    /// Ккал не сходятся с БЖУ больше чем на 20 %. Это предупреждение, а не отказ:
    /// клетчатка и алкоголь дают честные расхождения.
    public var hasEnergyMismatch: Bool {
        let expected = Self.energy(proteinG: proteinG, carbsG: carbsG, fatG: fatG)
        // Делить на ккал нельзя: у воды там 0. Поэтому сравниваем произведения.
        return abs(expected - kcal) * 100 > kcal * 20
    }

    public var isValid: Bool {
        [kcal, proteinG, carbsG, fatG].allSatisfy { !$0.isNaN && $0 >= 0 }
    }

    public var roundedToHundredths: Per100 {
        Per100(
            kcal: kcal.roundedToHundredths,
            proteinG: proteinG.roundedToHundredths,
            carbsG: carbsG.roundedToHundredths,
            fatG: fatG.roundedToHundredths
        )
    }
}

/// КБЖУ съеденного: порции, дня или цели на день.
public struct Nutrition: Codable, Sendable, Equatable {
    public var kcal: Decimal
    public var proteinG: Decimal
    public var carbsG: Decimal
    public var fatG: Decimal

    public static let zero = Nutrition(kcal: 0, proteinG: 0, carbsG: 0, fatG: 0)

    public init(kcal: Decimal, proteinG: Decimal, carbsG: Decimal, fatG: Decimal) {
        self.kcal = kcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
    }

    public static func + (left: Nutrition, right: Nutrition) -> Nutrition {
        Nutrition(
            kcal: left.kcal + right.kcal,
            proteinG: left.proteinG + right.proteinG,
            carbsG: left.carbsG + right.carbsG,
            fatG: left.fatG + right.fatG
        )
    }

    public var isValid: Bool {
        [kcal, proteinG, carbsG, fatG].allSatisfy { !$0.isNaN && $0 >= 0 }
    }

    public var roundedToHundredths: Nutrition {
        Nutrition(
            kcal: kcal.roundedToHundredths,
            proteinG: proteinG.roundedToHundredths,
            carbsG: carbsG.roundedToHundredths,
            fatG: fatG.roundedToHundredths
        )
    }
}
