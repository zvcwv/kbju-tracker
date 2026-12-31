import Foundation
import KBJUCore

extension SchemaV1.Food {
    convenience init(_ record: FoodRecord) {
        self.init(
            id: record.id, name: record.name, nameKo: record.nameKo, barcode: record.barcode,
            basis: record.basis.rawValue, kcal100: record.per100.kcal,
            protein100: record.per100.proteinG, carbs100: record.per100.carbsG,
            fat100: record.per100.fatG, packageAmount: record.packageAmount,
            source: record.source.rawValue, sourceRef: record.sourceRef,
            updatedAt: record.updatedAt)
    }

    func update(from record: FoodRecord) {
        name = record.name
        nameKo = record.nameKo
        barcode = record.barcode
        basis = record.basis.rawValue
        kcal100 = record.per100.kcal
        protein100 = record.per100.proteinG
        carbs100 = record.per100.carbsG
        fat100 = record.per100.fatG
        packageAmount = record.packageAmount
        source = record.source.rawValue
        sourceRef = record.sourceRef
        updatedAt = record.updatedAt
    }

    func record() throws -> FoodRecord {
        guard let basis = AmountUnit(rawValue: basis) else {
            throw BrokenRowError(details: "продукт \(name)")
        }
        return FoodRecord(
            id: id, name: name, nameKo: nameKo, barcode: barcode, basis: basis,
            per100: Per100(kcal: kcal100, proteinG: protein100, carbsG: carbs100, fatG: fat100),
            packageAmount: packageAmount, source: FoodSource(rawValue: source),
            sourceRef: sourceRef, updatedAt: updatedAt)
    }
}

extension SchemaV1.FoodAlias {
    convenience init(_ record: AliasRecord) {
        self.init(
            id: record.id, alias: record.alias, foodID: record.foodID,
            defaultGrams: record.defaultGrams, recentGrams: record.recentGrams,
            uses: record.uses, lastUsedAt: record.lastUsedAt, updatedAt: record.updatedAt)
    }

    /// `alias` не меняется: по нему строку и нашли.
    func update(from record: AliasRecord) {
        id = record.id
        foodID = record.foodID
        defaultGrams = record.defaultGrams
        recentGrams = record.recentGrams
        uses = record.uses
        lastUsedAt = record.lastUsedAt
        updatedAt = record.updatedAt
    }

    func record() -> AliasRecord {
        AliasRecord(
            id: id, alias: alias, foodID: foodID, defaultGrams: defaultGrams,
            recentGrams: recentGrams, uses: uses, lastUsedAt: lastUsedAt, updatedAt: updatedAt)
    }
}

extension SchemaV1.Correction {
    convenience init(_ record: CorrectionRecord) {
        self.init(
            id: record.id, analysisID: record.analysisID, itemIndex: record.itemIndex,
            predictedJSON: record.predictedJSON, finalJSON: record.finalJSON,
            createdAt: record.createdAt)
    }

    func update(from record: CorrectionRecord) {
        analysisID = record.analysisID
        itemIndex = record.itemIndex
        predictedJSON = record.predictedJSON
        finalJSON = record.finalJSON
        createdAt = record.createdAt
    }

    func record() -> CorrectionRecord {
        CorrectionRecord(
            id: id, analysisID: analysisID, itemIndex: itemIndex, predictedJSON: predictedJSON,
            finalJSON: finalJSON, createdAt: createdAt)
    }
}
