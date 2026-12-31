import Foundation

/// Взвешивание. На один день одно значение, новое заменяет старое.
public struct WeightRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var dayKey: DayKey
    public var kg: Decimal
    public var updatedAt: Date

    public init(id: UUID, dayKey: DayKey, kg: Decimal, updatedAt: Date) {
        self.id = id
        self.dayKey = dayKey
        self.kg = kg
        self.updatedAt = updatedAt
    }

    /// Ловит опечатки вроде 7 или 700 вместо 70.
    public static func isValid(kg: Decimal) -> Bool {
        !kg.isNaN && kg >= 20 && kg <= 400
    }
}
