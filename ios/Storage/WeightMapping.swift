import Foundation
import KBJUCore

extension SchemaV1.Weight {
    convenience init(_ record: WeightRecord) {
        self.init(
            id: record.id, dayKey: record.dayKey.description, kg: record.kg,
            updatedAt: record.updatedAt)
    }

    /// `dayKey` не меняется: по нему строку и нашли.
    func update(from record: WeightRecord) {
        id = record.id
        kg = record.kg
        updatedAt = record.updatedAt
    }

    func record() throws -> WeightRecord {
        guard let day = DayKey(dayKey) else { throw BrokenRowError(details: "вес за \(dayKey)") }
        return WeightRecord(id: id, dayKey: day, kg: kg, updatedAt: updatedAt)
    }
}
