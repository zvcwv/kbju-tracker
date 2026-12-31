import Foundation

public struct RememberedFood: Sendable, Equatable {
    public var food: FoodRecord
    /// Обычная порция пользователя.
    public var grams: Decimal

    public init(food: FoodRecord, grams: Decimal) {
        self.food = food
        self.grams = grams
    }
}

/// Что приложение уже знает о еде пользователя.
@MainActor
public protocol FoodMemory {
    /// Первое совпадение по любому из названий.
    func remembered(names: [String]) throws -> RememberedFood?
    func remembered(barcode: Barcode) throws -> FoodRecord?
    /// Запоминает товар из базы: второй скан сработает без сети.
    func cache(_ product: CatalogProduct) throws -> FoodRecord
}

extension FoodRecord {
    public init(_ product: CatalogProduct, id: UUID, now: Date) {
        self.init(
            id: id, name: product.name, nameKo: product.nameKo, barcode: product.barcode.digits,
            basis: product.unit, per100: product.per100, packageAmount: product.packageAmount,
            source: .openFoodFacts,
            sourceRef: "https://world.openfoodfacts.org/product/\(product.barcode)",
            updatedAt: now)
    }
}

extension AliasRecord {
    static let maxRecent = 5

    public init(alias: String, foodID: UUID, grams: Decimal, now: Date) {
        self.init(
            id: UUID(), alias: alias, foodID: foodID, defaultGrams: grams, recentGrams: [grams],
            uses: 1, lastUsedAt: now, updatedAt: now)
    }

    /// Обычная порция это медиана: один праздничный ужин её не сдвинет.
    public func used(foodID: UUID, grams: Decimal, now: Date) -> AliasRecord {
        var result = self
        result.foodID = foodID
        result.recentGrams = Array((recentGrams + [grams]).suffix(Self.maxRecent))
        result.defaultGrams = median(result.recentGrams).roundedToHundredths
        result.uses += 1
        result.lastUsedAt = now
        result.updatedAt = now
        return result
    }
}

private func median(_ values: [Decimal]) -> Decimal {
    let sorted = values.sorted()
    let middle = sorted.count / 2
    return sorted.count.isMultiple(of: 2)
        ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
}

extension CorrectionRecord {
    private struct Snapshot: Encodable {
        let name: String
        let grams: Decimal
        let per100: Per100
    }

    /// `nil`: модель угадала или блюдо пришло не от модели.
    public init?(suggestion: FoodSuggestion, draft: EntryDraft?, now: Date) {
        guard let analysisID = suggestion.analysisID else { return nil }
        if let draft, draft.name == suggestion.name, draft.grams == suggestion.grams,
            draft.per100 == suggestion.per100
        {
            return nil
        }
        let predicted = Snapshot(
            name: suggestion.name, grams: suggestion.grams, per100: suggestion.per100)
        let final = draft.map { Snapshot(name: $0.name, grams: $0.grams, per100: $0.per100) }
        guard let predictedJSON = Self.json(predicted), let finalJSON = Self.json(final) else {
            return nil
        }
        self.init(
            id: UUID(), analysisID: analysisID, itemIndex: suggestion.itemIndex,
            predictedJSON: predictedJSON, finalJSON: finalJSON, createdAt: now)
    }

    private static func json(_ value: some Encodable) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) }
    }
}
