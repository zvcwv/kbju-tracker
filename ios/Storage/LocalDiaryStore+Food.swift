import Foundation
import KBJUCore
import SwiftData

extension LocalDiaryStore {
    func confirm(_ foods: [ConfirmedFood], pending: UUID?) throws {
        let moment = now().roundedToMilliseconds
        try commit {
            for item in foods { try write(item, moment) }
            if let row = try pending.flatMap(pendingRow) { context.delete(row) }
        }
    }

    private func write(_ item: ConfirmedFood, _ moment: Date) throws {
        let draft = item.finalDraft
        if let draft, try entryRow(draft.id) != nil { return }

        if let suggestion = item.suggestion,
            let correction = CorrectionRecord(suggestion: suggestion, draft: draft, now: moment),
            try correctionRow(correction.id) == nil
        {
            context.insert(SchemaV1.Correction(correction))
        }

        guard let draft else { return }
        var entry = try EntryRecord(
            draft: draft, previous: nil, now: moment, timeZone: timeZone())
        entry.foodID = try remember(draft, item.suggestion, moment).id
        context.insert(SchemaV1.Entry(entry))
    }

    private func remember(
        _ draft: EntryDraft, _ suggestion: FoodSuggestion?, _ moment: Date
    ) throws -> FoodRecord {
        let byID = try draft.foodID.flatMap { try foodRow($0) }
        let byBarcode = try suggestion?.barcode.flatMap { try foodRow($0) }
        let byName = try aliasRow(NameKey.make(draft.name)).flatMap { try foodRow($0.foodID) }
        let food = FoodRecord.remembered(
            draft, suggestion: suggestion, byID: try byID?.record(),
            byBarcode: try byBarcode?.record(), byName: try byName?.record(), now: moment)

        if let row = try foodRow(food.id) {
            row.update(from: food)
        } else {
            context.insert(SchemaV1.Food(food))
        }

        let names = Set([draft.name, draft.nameKo].compactMap(\.self).map(NameKey.make))
        for alias in names where !alias.isEmpty {
            let grams = draft.grams.roundedToHundredths
            if let row = try aliasRow(alias) {
                row.update(from: row.record().used(foodID: food.id, grams: grams, now: moment))
            } else {
                context.insert(
                    SchemaV1.FoodAlias(
                        AliasRecord(alias: alias, foodID: food.id, grams: grams, now: moment)))
            }
        }
        return food
    }

    /// Поправили КБЖУ в старой записи: в следующий раз берём исправленное.
    /// Другие записи не меняются, у каждой своя копия цифр.
    func correctFood(from old: EntryRecord, to new: EntryRecord) throws {
        guard old.per100 != new.per100, let id = new.foodID, let row = try foodRow(id) else {
            return
        }
        var food = try row.record()
        // Блюдо переименовали: это уже другой продукт.
        let names = [food.name, food.nameKo].compactMap(\.self).map(NameKey.make)
        guard food.per100 != new.per100, names.contains(NameKey.make(new.name)) else { return }
        food.per100 = new.per100
        food.basis = new.unit
        food.source = new.source
        food.sourceRef = new.sourceRef
        food.updatedAt = new.updatedAt
        row.update(from: food)
    }

    private func foodRow(_ id: UUID) throws -> SchemaV1.Food? {
        try context.fetch(FetchDescriptor<SchemaV1.Food>(predicate: #Predicate { $0.id == id }))
            .first
    }

    private func foodRow(_ barcode: Barcode) throws -> SchemaV1.Food? {
        let digits = barcode.digits
        return try context.fetch(
            FetchDescriptor<SchemaV1.Food>(
                predicate: #Predicate { $0.barcode == digits },
                sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        ).first
    }

    private func aliasRow(_ alias: String) throws -> SchemaV1.FoodAlias? {
        try context.fetch(
            FetchDescriptor<SchemaV1.FoodAlias>(predicate: #Predicate { $0.alias == alias })
        ).first
    }

    private func correctionRow(_ id: UUID) throws -> SchemaV1.Correction? {
        try context.fetch(
            FetchDescriptor<SchemaV1.Correction>(predicate: #Predicate { $0.id == id })
        ).first
    }
}

extension LocalDiaryStore: FoodMemory {
    func remembered(names: [String]) throws -> RememberedFood? {
        for name in names {
            let key = NameKey.make(name)
            if !key.isEmpty, let alias = try aliasRow(key), let food = try foodRow(alias.foodID) {
                return RememberedFood(food: try food.record(), grams: alias.defaultGrams)
            }
        }
        return nil
    }

    func remembered(barcode: Barcode) throws -> FoodRecord? {
        try foodRow(barcode)?.record()
    }

    func cache(_ product: CatalogProduct) throws -> FoodRecord {
        if let known = try foodRow(product.barcode) { return try known.record() }
        let food = FoodRecord(product, id: UUID(), now: now().roundedToMilliseconds)
        try commit { context.insert(SchemaV1.Food(food)) }
        return food
    }
}

extension LocalDiaryStore: FoodHistory {
    func recentFoods(limit: Int) throws -> [FoodSuggestion] {
        try foods(sortedBy: [SortDescriptor(\.lastUsedAt, order: .reverse)], limit: limit)
    }

    func frequentFoods(limit: Int) throws -> [String] {
        try foods(sortedBy: Self.byUse, limit: limit).map(\.name)
    }

    func searchFoods(_ text: String) throws -> [FoodSuggestion] {
        let key = NameKey.make(text)
        guard !key.isEmpty else { return [] }
        let starts = try foods(sortedBy: Self.byUse, limit: 20) { $0.hasPrefix(key) }
        let contains = try foods(sortedBy: Self.byUse, limit: 20) { $0.contains(key) }
        let known = Set(starts.map(\.foodID))
        return Array((starts + contains.filter { !known.contains($0.foodID) }).prefix(20))
    }

    private static var byUse: [SortDescriptor<SchemaV1.FoodAlias>] {
        [
            SortDescriptor(\.uses, order: .reverse), SortDescriptor(\.lastUsedAt, order: .reverse),
        ]
    }

    /// У блюда бывает два названия, русское и корейское. В списке оно одно.
    private func foods(
        sortedBy order: [SortDescriptor<SchemaV1.FoodAlias>], limit: Int,
        where matches: (String) -> Bool = { _ in true }
    ) throws -> [FoodSuggestion] {
        var seen = Set<UUID>()
        var result: [FoodSuggestion] = []
        // Блюда одного «Записать» совпадают по времени: без названия порядок бы прыгал.
        let order = order + [SortDescriptor(\.alias)]
        for alias in try context.fetch(FetchDescriptor<SchemaV1.FoodAlias>(sortBy: order)) {
            if result.count == limit { break }
            guard matches(alias.alias), seen.insert(alias.foodID).inserted,
                let food = try foodRow(alias.foodID)
            else { continue }
            result.append(
                FoodSuggestion(try food.record(), grams: alias.defaultGrams, origin: .recent))
        }
        return result
    }
}
