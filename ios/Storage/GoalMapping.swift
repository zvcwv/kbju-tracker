import Foundation
import KBJUCore

extension SchemaV1.Goal {
    convenience init(_ record: GoalRecord) {
        self.init(
            id: record.id, kcal: record.target.kcal, proteinG: record.target.proteinG,
            carbsG: record.target.carbsG, fatG: record.target.fatG,
            validFrom: record.validFrom.description, updatedAt: record.updatedAt)
    }

    /// `validFrom` не меняется: по нему строку и нашли.
    func update(from record: GoalRecord) {
        id = record.id
        kcal = record.target.kcal
        proteinG = record.target.proteinG
        carbsG = record.target.carbsG
        fatG = record.target.fatG
        updatedAt = record.updatedAt
    }

    func record() throws -> GoalRecord {
        guard let day = DayKey(validFrom) else {
            throw BrokenRowError(details: "цель с \(validFrom)")
        }
        return GoalRecord(
            id: id,
            target: Nutrition(kcal: kcal, proteinG: proteinG, carbsG: carbsG, fatG: fatG),
            validFrom: day, updatedAt: updatedAt)
    }
}
