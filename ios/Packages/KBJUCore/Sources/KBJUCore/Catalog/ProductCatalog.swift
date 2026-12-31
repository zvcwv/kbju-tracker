import Foundation

/// База товаров по штрихкоду. В версии 2 за протоколом встанет свой сервер.
public protocol ProductCatalog: Sendable {
    func product(barcode: Barcode) async throws(CatalogError) -> CatalogAnswer
}

public enum CatalogAnswer: Sendable, Equatable {
    case found(CatalogProduct)
    /// Товар в базе есть, но его КБЖУ брать нельзя. Помогает фото этикетки.
    case noNutrition(name: String?)
    case notFound
}

public struct CatalogProduct: Sendable, Equatable {
    public var barcode: Barcode
    public var name: String
    public var nameKo: String?
    public var brand: String?
    public var per100: Per100
    public var unit: AmountUnit
    public var packageAmount: Decimal?
    public var warnings: [FoodWarning]

    public init(
        barcode: Barcode, name: String, nameKo: String?, brand: String?, per100: Per100,
        unit: AmountUnit, packageAmount: Decimal?, warnings: [FoodWarning]
    ) {
        self.barcode = barcode
        self.name = name
        self.nameKo = nameKo
        self.brand = brand
        self.per100 = per100
        self.unit = unit
        self.packageAmount = packageAmount
        self.warnings = warnings
    }
}

public enum CatalogError: Error, Sendable, CaseIterable {
    case offline, timeout, busy, unavailable, badResponse, cancelled

    public var text: String {
        switch self {
        case .offline, .timeout: "Нет связи с базой товаров"
        case .busy: "База товаров перегружена. Попробуй через минуту."
        case .unavailable: "База товаров не отвечает"
        case .badResponse: "Не удалось разобрать ответ базы"
        case .cancelled: "Отменено"
        }
    }
}

/// База без сети: для тестов, превью и работы над экранами.
public struct FakeCatalog: ProductCatalog {
    public var products: [CatalogProduct]
    public var error: CatalogError?

    public init(products: [CatalogProduct] = [.sample], error: CatalogError? = nil) {
        self.products = products
        self.error = error
    }

    public func product(barcode: Barcode) async throws(CatalogError) -> CatalogAnswer {
        if let error { throw error }
        return products.first { $0.barcode == barcode }.map { .found($0) } ?? .notFound
    }
}

extension CatalogProduct {
    public static let sample = CatalogProduct(
        barcode: Barcode(checked: "8801043014809"), name: "Shin Ramyun", nameKo: "신라면",
        brand: "Nongshim", per100: Per100(kcal: 421, proteinG: 8, carbsG: 62, fatG: 14),
        unit: .g, packageAmount: 120, warnings: [])
}

extension Barcode {
    /// Для кодов, записанных прямо в программе.
    init(checked digits: String) {
        self.digits = digits
    }
}
