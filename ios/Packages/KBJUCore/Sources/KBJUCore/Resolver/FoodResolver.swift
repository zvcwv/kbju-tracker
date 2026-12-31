import Foundation

/// Находит КБЖУ для того, что назвала модель: сначала история, потом оценка модели.
/// По штрихкоду: история, потом база товаров.
@MainActor
public struct FoodResolver {
    public enum BarcodeAnswer: Sendable, Equatable {
        case found(FoodSuggestion)
        case noNutrition(name: String?)
        case notFound
    }

    private let memory: any FoodMemory
    private let catalog: any ProductCatalog

    public init(memory: any FoodMemory, catalog: any ProductCatalog) {
        self.memory = memory
        self.catalog = catalog
    }

    /// `scaleGrams`: вес всей тарелки с кухонных весов.
    public func photo(
        _ analysis: Analysis<PhotoResult>, scaleGrams: Decimal? = nil
    ) throws -> [FoodSuggestion] {
        let result = scaleGrams.map(analysis.result.scaled) ?? analysis.result
        return try result.items.enumerated().map { index, item in
            var food = try suggestion(
                names: [item.nameRu, item.nameKo, item.nameEn], nameKo: item.nameKo,
                fallback: item.fallbackPer100, grams: item.grams, origin: .photo)
            food.gramsRange =
                min(item.gramsLow, item.gramsHigh)...max(item.gramsLow, item.gramsHigh)
            food.analysisID = analysis.id
            food.itemIndex = index
            return food
        }
    }

    public func text(_ analysis: Analysis<TextResult>) throws -> [FoodSuggestion] {
        try analysis.result.items.enumerated().map { index, item in
            let names = [item.nameRu, item.nameKo, item.nameEn]
            var food = try suggestion(
                names: names, nameKo: item.nameKo, fallback: item.fallbackPer100,
                grams: item.grams, origin: .text)
            if item.gramsGuessed {
                if let known = try memory.remembered(names: names.compactMap(\.self)) {
                    food.grams = known.grams
                } else {
                    food.warnings.append(.gramsGuessed)
                }
            }
            food.analysisID = analysis.id
            food.itemIndex = index
            return food
        }
    }

    /// `nil`, пока пользователь не вписал поля, которые не прочитались.
    public func label(
        _ label: LabelFood, analysisID: UUID?, barcode: Barcode?
    ) -> FoodSuggestion? {
        guard let per100 = label.per100 else { return nil }
        return FoodSuggestion(
            name: label.name ?? "Продукт с этикетки", nameKo: nil,
            grams: label.packageAmount ?? 100, per100: per100, unit: label.unit, source: .label,
            origin: .label, barcode: barcode, packageAmount: label.packageAmount,
            warnings: label.warnings, analysisID: analysisID)
    }

    public func barcode(_ code: Barcode) async throws -> BarcodeAnswer {
        if let food = try memory.remembered(barcode: code) { return .found(scanned(food)) }
        switch try await catalog.product(barcode: code) {
        case .found(let product):
            var food = scanned(try memory.cache(product))
            food.warnings = product.warnings
            return .found(food)
        case .noNutrition(let name): return .noNutrition(name: name)
        case .notFound: return .notFound
        }
    }

    private func scanned(_ food: FoodRecord) -> FoodSuggestion {
        FoodSuggestion(food, grams: food.packageAmount ?? 100, origin: .barcode)
    }

    private func suggestion(
        names: [String?], nameKo: String?, fallback: Per100, grams: Decimal, origin: EntryOrigin
    ) throws -> FoodSuggestion {
        let names = names.compactMap(\.self)
        if let known = try memory.remembered(names: names) {
            return FoodSuggestion(known.food, grams: grams, origin: origin)
        }
        return FoodSuggestion(
            name: names.first ?? "", nameKo: nameKo, grams: grams, per100: fallback, unit: .g,
            source: .aiEstimate, origin: origin,
            warnings: fallback.hasEnergyMismatch ? [.energyMismatch] : [])
    }
}
