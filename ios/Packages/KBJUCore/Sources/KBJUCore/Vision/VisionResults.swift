import Foundation

public enum Confidence: String, Codable, Sendable {
    case high, medium, low
}

public struct PhotoItem: Codable, Sendable, Equatable {
    public var nameRu: String
    public var nameKo: String?
    public var nameEn: String
    public var grams: Decimal
    public var gramsLow: Decimal
    public var gramsHigh: Decimal
    public var confidence: Confidence
    public var fallbackPer100: Per100

    public init(
        nameRu: String, nameKo: String?, nameEn: String, grams: Decimal, gramsLow: Decimal,
        gramsHigh: Decimal, confidence: Confidence, fallbackPer100: Per100
    ) {
        self.nameRu = nameRu
        self.nameKo = nameKo
        self.nameEn = nameEn
        self.grams = grams
        self.gramsLow = gramsLow
        self.gramsHigh = gramsHigh
        self.confidence = confidence
        self.fallbackPer100 = fallbackPer100
    }
}

public struct PhotoResult: Codable, Sendable, Equatable {
    public var isFood: Bool
    public var items: [PhotoItem]

    public init(isFood: Bool, items: [PhotoItem]) {
        self.isFood = isFood
        self.items = items
    }
}

/// На что указаны цифры этикетки.
public enum LabelBasis: String, Codable, Sendable {
    case per100 = "per_100"
    case perServing = "per_serving"
    case perPackage = "per_package"
    case unclear
}

public struct LabelResult: Codable, Sendable, Equatable {
    public var readable: Bool
    public var productName: String?
    public var basis: LabelBasis
    public var unit: AmountUnit
    public var basisAmount: Decimal?
    public var packageAmount: Decimal?
    public var kcal: Decimal?
    public var proteinG: Decimal?
    public var carbsG: Decimal?
    public var fatG: Decimal?

    public init(
        readable: Bool, productName: String?, basis: LabelBasis, unit: AmountUnit,
        basisAmount: Decimal?, packageAmount: Decimal?, kcal: Decimal?, proteinG: Decimal?,
        carbsG: Decimal?, fatG: Decimal?
    ) {
        self.readable = readable
        self.productName = productName
        self.basis = basis
        self.unit = unit
        self.basisAmount = basisAmount
        self.packageAmount = packageAmount
        self.kcal = kcal
        self.proteinG = proteinG
        self.carbsG = carbsG
        self.fatG = fatG
    }
}

public struct TextItem: Codable, Sendable, Equatable {
    /// Кусок исходного текста, из которого получилось блюдо.
    public var original: String
    public var nameRu: String
    public var nameKo: String?
    public var nameEn: String
    public var grams: Decimal
    public var gramsGuessed: Bool
    public var fallbackPer100: Per100

    public init(
        original: String, nameRu: String, nameKo: String?, nameEn: String, grams: Decimal,
        gramsGuessed: Bool, fallbackPer100: Per100
    ) {
        self.original = original
        self.nameRu = nameRu
        self.nameKo = nameKo
        self.nameEn = nameEn
        self.grams = grams
        self.gramsGuessed = gramsGuessed
        self.fallbackPer100 = fallbackPer100
    }
}

public struct TextResult: Codable, Sendable, Equatable {
    public var items: [TextItem]

    public init(items: [TextItem]) {
        self.items = items
    }
}
