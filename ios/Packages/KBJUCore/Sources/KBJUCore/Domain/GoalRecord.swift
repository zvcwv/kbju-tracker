import Foundation

/// Цель на день. Действует с `validFrom` до следующей цели, поэтому старые дни сравниваются
/// с той целью, которая была тогда.
public struct GoalRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var target: Nutrition
    public var validFrom: DayKey
    public var updatedAt: Date

    /// Пока пользователь не задал свою цель. Набор массы, числа из docs/PRODUCT.md.
    public static let defaultTarget = Nutrition(
        kcal: 2600, proteinG: 120, carbsG: 370, fatG: 70)

    public init(id: UUID, target: Nutrition, validFrom: DayKey, updatedAt: Date) {
        self.id = id
        self.target = target
        self.validFrom = validFrom
        self.updatedAt = updatedAt
    }

    /// Ккал и белок больше нуля: на них делят кольца. Сверху предел от опечаток.
    public static func isValid(_ target: Nutrition) -> Bool {
        target.isValid && target.kcal > 0 && target.proteinG > 0 && target.kcal <= 20_000
            && [target.proteinG, target.carbsG, target.fatG].allSatisfy { $0 <= 5_000 }
    }
}

extension Sequence where Element == GoalRecord {
    public func target(on day: DayKey) -> Nutrition {
        filter { $0.validFrom <= day }.max { $0.validFrom < $1.validFrom }?.target
            ?? GoalRecord.defaultTarget
    }
}
