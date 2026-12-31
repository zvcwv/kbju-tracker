import Foundation
import KBJUCore
import SwiftData

/// Строка в базе не читается. Такого быть не должно, но молча терять запись нельзя.
struct BrokenRowError: Error, LocalizedError {
    let details: String

    var errorDescription: String? { "В базе есть повреждённая запись: \(details)" }
}

extension SchemaV1.Entry {
    convenience init(_ record: EntryRecord) {
        self.init(
            id: record.id, name: record.name, nameKo: record.nameKo, grams: record.grams,
            unit: record.unit.rawValue,
            kcal100: record.per100.kcal, protein100: record.per100.proteinG,
            carbs100: record.per100.carbsG, fat100: record.per100.fatG,
            kcal: record.total.kcal, proteinG: record.total.proteinG,
            carbsG: record.total.carbsG, fatG: record.total.fatG,
            source: record.source.rawValue, sourceRef: record.sourceRef,
            origin: record.origin.rawValue, meal: record.meal.rawValue, eatenAt: record.eatenAt,
            dayKey: record.dayKey.description, foodID: record.foodID,
            analysisID: record.analysisID, createdAt: record.createdAt,
            updatedAt: record.updatedAt, deletedAt: record.deletedAt)
    }

    func update(from record: EntryRecord) {
        name = record.name
        nameKo = record.nameKo
        grams = record.grams
        unit = record.unit.rawValue
        kcal100 = record.per100.kcal
        protein100 = record.per100.proteinG
        carbs100 = record.per100.carbsG
        fat100 = record.per100.fatG
        kcal = record.total.kcal
        proteinG = record.total.proteinG
        carbsG = record.total.carbsG
        fatG = record.total.fatG
        source = record.source.rawValue
        sourceRef = record.sourceRef
        origin = record.origin.rawValue
        meal = record.meal.rawValue
        eatenAt = record.eatenAt
        dayKey = record.dayKey.description
        foodID = record.foodID
        analysisID = record.analysisID
        createdAt = record.createdAt
        updatedAt = record.updatedAt
        deletedAt = record.deletedAt
    }

    func record() throws -> EntryRecord {
        guard let day = DayKey(dayKey), let origin = EntryOrigin(rawValue: origin),
            let meal = Meal(rawValue: meal), let unit = AmountUnit(rawValue: unit)
        else { throw BrokenRowError(details: "\(name), \(dayKey)") }

        return EntryRecord(
            id: id, name: name, nameKo: nameKo, grams: grams, unit: unit,
            per100: Per100(kcal: kcal100, proteinG: protein100, carbsG: carbs100, fatG: fat100),
            total: Nutrition(kcal: kcal, proteinG: proteinG, carbsG: carbsG, fatG: fatG),
            source: FoodSource(rawValue: source), sourceRef: sourceRef, origin: origin,
            meal: meal, eatenAt: eatenAt, dayKey: day, foodID: foodID, analysisID: analysisID,
            createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt)
    }
}
