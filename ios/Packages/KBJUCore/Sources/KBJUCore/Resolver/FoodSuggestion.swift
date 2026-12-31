import Foundation

/// Блюдо на экране подтверждения. В дневник попадёт только после «Записать».
public struct FoodSuggestion: Sendable, Equatable, Identifiable {
    /// Станет `id` записи.
    public var id: UUID
    public var name: String
    public var nameKo: String?
    public var grams: Decimal
    /// Насколько модель не уверена в весе.
    public var gramsRange: ClosedRange<Decimal>?
    public var per100: Per100
    public var unit: AmountUnit
    public var source: FoodSource
    public var sourceRef: String?
    public var origin: EntryOrigin
    public var foodID: UUID?
    public var barcode: Barcode?
    public var packageAmount: Decimal?
    public var warnings: [FoodWarning]
    public var analysisID: UUID?
    public var itemIndex: Int

    public init(
        id: UUID = UUID(), name: String, nameKo: String?, grams: Decimal,
        gramsRange: ClosedRange<Decimal>? = nil, per100: Per100, unit: AmountUnit,
        source: FoodSource, sourceRef: String? = nil, origin: EntryOrigin, foodID: UUID? = nil,
        barcode: Barcode? = nil, packageAmount: Decimal? = nil, warnings: [FoodWarning] = [],
        analysisID: UUID? = nil, itemIndex: Int = 0
    ) {
        self.id = id
        self.name = name
        self.nameKo = nameKo
        self.grams = grams
        self.gramsRange = gramsRange
        self.per100 = per100
        self.unit = unit
        self.source = source
        self.sourceRef = sourceRef
        self.origin = origin
        self.foodID = foodID
        self.barcode = barcode
        self.packageAmount = packageAmount
        self.warnings = warnings
        self.analysisID = analysisID
        self.itemIndex = itemIndex
    }

    /// Блюдо из истории пользователя.
    public init(_ food: FoodRecord, grams: Decimal, origin: EntryOrigin) {
        self.init(
            name: food.name, nameKo: food.nameKo, grams: grams, per100: food.per100,
            unit: food.basis, source: food.source, sourceRef: food.sourceRef, origin: origin,
            foodID: food.id, barcode: food.barcode.flatMap(Barcode.init),
            packageAmount: food.packageAmount,
            warnings: food.per100.hasEnergyMismatch ? [.energyMismatch] : [])
    }

    public var total: Nutrition { per100.portion(grams: grams) }

    public func draft(meal: Meal, eatenAt: Date) -> EntryDraft {
        EntryDraft(
            id: id, name: name, nameKo: nameKo, grams: grams, unit: unit, per100: per100,
            source: source,
            sourceRef: sourceRef, origin: origin, meal: meal, eatenAt: eatenAt, foodID: foodID,
            analysisID: analysisID)
    }
}

/// Что пользователь оставил на экране подтверждения.
public struct ConfirmedFood: Sendable, Equatable {
    /// `nil`: блюдо добавили руками.
    public var suggestion: FoodSuggestion?
    /// `nil`: блюдо убрали, в дневник оно не идёт.
    public var draft: EntryDraft?

    public init(suggestion: FoodSuggestion?, draft: EntryDraft?) {
        self.suggestion = suggestion
        self.draft = draft
    }

    /// Черновик, готовый к записи. Цифры поправил человек: источник теперь он, а не модель.
    public var finalDraft: EntryDraft? {
        guard var draft else { return nil }
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.per100 = draft.per100.roundedToHundredths
        // Другой продукт это замена, а не правка цифр: у него свой источник.
        if let suggestion, draft.source == suggestion.source, draft.foodID == suggestion.foodID,
            draft.per100 != suggestion.per100.roundedToHundredths
        {
            draft.source = .manual
            draft.sourceRef = nil
        }
        return draft
    }
}
