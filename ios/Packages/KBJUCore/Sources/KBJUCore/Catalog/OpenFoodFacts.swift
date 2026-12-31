import Foundation

/// Open Food Facts, API v3.6. Ключ не нужен. Данные вносят люди, поэтому проверяем их сами.
public struct OpenFoodFacts: ProductCatalog {
    private let session: URLSession
    private let userAgent: String

    /// `contact` из `Local.xcconfig`: база просит указывать, кто шлёт запросы.
    public init(
        appVersion: String, contact: String?, session: URLSession = OpenFoodFacts.session()
    ) {
        self.session = session
        let contact = contact?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let isSafe = contact.utf8.allSatisfy { (0x20...0x7E).contains($0) }
        userAgent =
            "KBJUTracker/\(appVersion)" + (contact.isEmpty || !isSafe ? "" : " (\(contact))")
    }

    public static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 15
        return URLSession(configuration: configuration)
    }

    public func product(barcode: Barcode) async throws(CatalogError) -> CatalogAnswer {
        let (data, status) = try await load(barcode)
        switch status {
        case 200, 404: break
        case 429, 503: throw .busy
        default: throw .unavailable
        }
        guard let body = try? Self.decoder.decode(Body.self, from: data) else {
            throw .badResponse
        }
        if body.result.id == "product_not_found" { return .notFound }
        guard status == 200, let product = body.product else { throw .badResponse }
        return answer(product, barcode)
    }

    private func load(_ barcode: Barcode) async throws(CatalogError) -> (Data, Int) {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "world.openfoodfacts.org"
        address.path = "/api/v3.6/product/\(barcode).json"
        address.queryItems = [
            URLQueryItem(
                name: "fields",
                value: "code,product_name,product_name_ko,brands,quantity,product_quantity,"
                    + "product_quantity_unit,serving_quantity,nutrition")
        ]
        guard let url = address.url else { throw .badResponse }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw .cancelled
            case .timedOut: throw .timeout
            default: throw .offline
            }
        } catch {
            throw error is CancellationError ? .cancelled : .offline
        }
    }

    private func answer(_ product: Body.Product, _ barcode: Barcode) -> CatalogAnswer {
        let nameKo = cleanedName(product.productNameKo)
        let name = cleanedName(product.productName) ?? nameKo ?? cleanedName(product.brands)

        guard let set = product.nutrition?.aggregatedSet, set.preparation == "as_sold",
            let unit = [("100g", AmountUnit.g), ("100ml", .ml)].first(where: { $0.0 == set.per })?
                .1,
            let kcal = set.amount("energy-kcal", unit: "kcal"),
            let protein = set.amount("proteins", unit: "g")
        else { return .noNutrition(name: name) }

        let carbs = set.amount("carbohydrates", unit: "g")
        let fat = set.amount("fat", unit: "g")
        let per100 = Per100(
            kcal: kcal, proteinG: protein, carbsG: carbs ?? 0, fatG: fat ?? 0
        ).roundedToHundredths
        guard per100.isPlausible else { return .noNutrition(name: name) }

        var warnings: [FoodWarning] = []
        if carbs == nil || fat == nil { warnings.append(.nutritionIncomplete) }
        if per100.hasEnergyMismatch { warnings.append(.energyMismatch) }

        // Вес упаковки берём, только если он в тех же единицах, что и КБЖУ.
        let package = product.productQuantity?.number?.roundedToHundredths
        let packageAmount =
            product.productQuantityUnit == unit.rawValue
            ? package.flatMap { $0 > 0 ? $0 : nil } : nil
        return .found(
            CatalogProduct(
                barcode: barcode, name: name ?? "Товар \(barcode)", nameKo: nameKo,
                brand: cleanedName(product.brands), per100: per100, unit: unit,
                packageAmount: packageAmount, warnings: warnings))
    }

    private static let decoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    private struct Body: Decodable {
        struct Outcome: Decodable {
            let id: String
        }
        struct Product: Decodable {
            let productName: String?
            let productNameKo: String?
            let brands: String?
            let productQuantity: LooseNumber?
            let productQuantityUnit: String?
            let nutrition: Nutrition?
        }
        struct Nutrition: Decodable {
            let aggregatedSet: NutrientSet?
        }
        struct NutrientSet: Decodable {
            let per: String?
            let preparation: String?
            let nutrients: [String: Nutrient]?

            /// `estimate` это расчёт по составу, а не цифра с упаковки: не берём.
            func amount(_ name: String, unit: String) -> Decimal? {
                guard let nutrient = nutrients?[name], nutrient.unit == unit,
                    nutrient.source != "estimate"
                else { return nil }
                return nutrient.value?.number
            }
        }
        struct Nutrient: Decodable {
            let value: LooseNumber?
            let unit: String?
            let source: String?
        }

        let result: Outcome
        let product: Product?
    }
}

/// Число, которое база иногда отдаёт строкой. Одно странное поле не должно ломать весь товар.
private struct LooseNumber: Decodable {
    let number: Decimal?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        number =
            (try? container.decode(Decimal.self))
            ?? (try? container.decode(String.self)).flatMap { Decimal(string: $0) }
    }
}
