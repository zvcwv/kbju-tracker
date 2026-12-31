import Foundation
import Testing

@testable import KBJUCore

func barcode(_ text: String) -> Barcode {
    guard let value = Barcode(text) else { fatalError("Не штрихкод: \(text)") }
    return value
}

struct BarcodeTests {
    @Test(arguments: [
        ("8801043014809", "8801043014809"), (" 8801043014809\n", "8801043014809"),
        // EAN-8
        ("96385074", "96385074"),
        // UPC-A из 12 цифр это тот же товар, что EAN-13 с нулём впереди.
        ("036000291452", "0036000291452"),
    ])
    func validCodes(input: String, expected: String) {
        #expect(Barcode(input)?.digits == expected)
    }

    @Test(arguments: [
        "", "123", "8801043014808", "88010430148091", "88010a3014809", "٨٨٠١٠٤٣٠١٤٨٠٩",
        "8801043014809/../x",
    ])
    func wrongCodes(input: String) {
        #expect(Barcode(input) == nil)
    }
}

struct OpenFoodFactsTests {
    private let shin = barcode("8801043014809")

    private func catalog(_ server: StubServer, contact: String? = nil) -> OpenFoodFacts {
        OpenFoodFacts(appVersion: "0.1.0", contact: contact, session: server.session)
    }

    private func answer(_ name: String, status: Int = 200) async throws -> CatalogAnswer {
        let server = StubServer(.http(status, fixture("off/\(name).json")))
        return try await catalog(server).product(barcode: shin)
    }

    private func found(_ name: String) async throws -> CatalogProduct {
        guard case .found(let product) = try await answer(name) else {
            throw CatalogError.badResponse
        }
        return product
    }

    @Test func requestFollowsDocumentation() async throws {
        let server = StubServer(.http(200, fixture("off/shin-ramyun.json")))

        _ = try await catalog(server, contact: "me@example.com").product(barcode: shin)

        let request = try #require(server.requests.first)
        #expect(request.url.host() == "world.openfoodfacts.org")
        #expect(request.url.path() == "/api/v3.6/product/8801043014809.json")
        #expect(request.url.query()?.contains("fields=code,product_name") == true)
        #expect(request.headers["User-Agent"] == "KBJUTracker/0.1.0 (me@example.com)")
    }

    @Test(arguments: [nil, "", "  ", "a\r\nX-Evil: 1"])
    func contactIsOptional(contact: String?) async throws {
        let server = StubServer(.http(200, fixture("off/shin-ramyun.json")))

        _ = try await catalog(server, contact: contact).product(barcode: shin)

        #expect(server.requests.first?.headers["User-Agent"] == "KBJUTracker/0.1.0")
    }

    @Test func realProductIsFound() async throws {
        let product = try await found("shin-ramyun")

        #expect(product.name == "Shin Ramyun")
        #expect(product.brand == "Nongshim")
        #expect(
            product.per100
                == Per100(
                    kcal: 421, proteinG: dec("8.1"), carbsG: dec("62.1"), fatG: dec("14.3")))
        #expect(product.unit == .g)
        #expect(product.packageAmount == 120)
        #expect(product.warnings.isEmpty)
    }

    @Test func koreanNameIsKept() async throws {
        let product = try await found("buldak")

        #expect(product.nameKo == "불닭볶음면")
        #expect(product.per100.kcal == 400)
        #expect(product.packageAmount == dec("140.05"))
    }

    @Test func missingProductIsNotAnError() async throws {
        #expect(try await answer("not-found", status: 404) == .notFound)
    }

    /// Товар есть, а КБЖУ взять нельзя: просим сфотографировать этикетку.
    @Test(arguments: [
        "no-kcal-edited", "estimated-edited", "per-serving-edited", "prepared-edited",
        "impossible-edited", "no-nutrition-edited",
    ])
    func unusableNutritionIsNotTaken(name: String) async throws {
        #expect(try await answer(name) == .noNutrition(name: "Shin Ramyun"))
    }

    @Test func missingFatIsZeroWithWarning() async throws {
        let product = try await found("no-fat-edited")

        #expect(product.per100.fatG == 0)
        #expect(product.warnings.contains(.nutritionIncomplete))
    }

    @Test func oddFieldDoesNotBreakProduct() async throws {
        let product = try await found("odd-types-edited")

        #expect(product.per100.kcal == 421)
        #expect(product.packageAmount == 120)
    }

    @Test func drinksUseMillilitres() async throws {
        #expect(try await found("millilitres-edited").unit == .ml)
    }

    @Test(arguments: [
        (503, CatalogError.busy), (429, .busy), (500, .unavailable), (403, .unavailable),
        (200, .badResponse),
    ])
    func serverErrors(status: Int, expected: CatalogError) async {
        let server = StubServer(.http(status, Data("<html>".utf8)))

        await #expect(throws: expected) { try await catalog(server).product(barcode: shin) }
        // Повтор только кнопкой: за частые запросы база банит.
        #expect(server.requests.count == 1)
    }

    /// 404 без ответа базы это чужая страница, а не «товара нет».
    @Test func foreign404IsNotNotFound() async {
        let server = StubServer(.http(404, Data("<html>".utf8)))

        await #expect(throws: CatalogError.badResponse) {
            try await catalog(server).product(barcode: shin)
        }
    }

    @Test(arguments: [
        (URLError.Code.notConnectedToInternet, CatalogError.offline), (.timedOut, .timeout),
        (.cancelled, .cancelled),
    ])
    func networkErrors(code: URLError.Code, expected: CatalogError) async {
        let server = StubServer(.failure(code))

        await #expect(throws: expected) { try await catalog(server).product(barcode: shin) }
    }

    @Test func everyErrorHasText() {
        #expect(CatalogError.allCases.allSatisfy { !$0.text.isEmpty })
    }
}

struct FakeCatalogTests {
    @Test func answersFromList() async throws {
        let product = CatalogProduct.sample
        let catalog = FakeCatalog(products: [product])

        #expect(try await catalog.product(barcode: product.barcode) == .found(product))
        #expect(try await catalog.product(barcode: barcode("96385074")) == .notFound)
        await #expect(throws: CatalogError.offline) {
            try await FakeCatalog(error: .offline).product(barcode: product.barcode)
        }
    }
}
