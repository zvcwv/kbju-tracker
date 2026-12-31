import Foundation

public enum AmountUnit: String, Codable, Sendable {
    case g, ml
}

/// Продукт, который уже встречался: с этикетки, из базы или введённый руками.
public struct FoodRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var nameKo: String?
    public var barcode: String?
    public var basis: AmountUnit
    public var per100: Per100
    public var packageAmount: Decimal?
    public var source: FoodSource
    public var sourceRef: String?
    public var updatedAt: Date

    public init(
        id: UUID, name: String, nameKo: String?, barcode: String?, basis: AmountUnit,
        per100: Per100, packageAmount: Decimal?, source: FoodSource, sourceRef: String?,
        updatedAt: Date
    ) {
        self.id = id
        self.name = name
        self.nameKo = nameKo
        self.barcode = barcode
        self.basis = basis
        self.per100 = per100
        self.packageAmount = packageAmount
        self.source = source
        self.sourceRef = sourceRef
        self.updatedAt = updatedAt
    }
}

/// Как пользователь называет продукт и сколько обычно ест.
public struct AliasRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var alias: String
    public var foodID: UUID
    public var defaultGrams: Decimal
    public var recentGrams: [Decimal]
    public var uses: Int
    public var lastUsedAt: Date
    public var updatedAt: Date

    public init(
        id: UUID, alias: String, foodID: UUID, defaultGrams: Decimal, recentGrams: [Decimal],
        uses: Int, lastUsedAt: Date, updatedAt: Date
    ) {
        self.id = id
        self.alias = alias
        self.foodID = foodID
        self.defaultGrams = defaultGrams
        self.recentGrams = recentGrams
        self.uses = uses
        self.lastUsedAt = lastUsedAt
        self.updatedAt = updatedAt
    }
}

/// Что предсказала модель и что оставил пользователь. После создания не меняется.
public struct CorrectionRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var analysisID: UUID
    public var itemIndex: Int
    public var predictedJSON: String
    public var finalJSON: String
    public var createdAt: Date

    public init(
        id: UUID, analysisID: UUID, itemIndex: Int, predictedJSON: String, finalJSON: String,
        createdAt: Date
    ) {
        self.id = id
        self.analysisID = analysisID
        self.itemIndex = itemIndex
        self.predictedJSON = predictedJSON
        self.finalJSON = finalJSON
        self.createdAt = createdAt
    }
}
