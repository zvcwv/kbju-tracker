import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct BarcodeStoreTests {
    private let code = CatalogProduct.sample.barcode

    @Test func knownCodeGivesFood() async throws {
        let store = BarcodeStore(try demoDependencies())

        #expect(await store.find(code.digits)?.name == "Shin Ramyun")
        #expect(store.state == .waiting)
    }

    @Test func typoIsNotSent() async throws {
        let store = BarcodeStore(try demoDependencies(catalog: FakeCatalog(error: .offline)))

        #expect(await store.find("8801043014808") == nil)
        #expect(store.state == .wrongCode)
    }

    @Test func missingProductOffersLabel() async throws {
        let store = BarcodeStore(try demoDependencies(catalog: FakeCatalog(products: [])))

        #expect(await store.find(code.digits) == nil)
        #expect(store.state == .needsLabel(code, "Этого товара нет в базе"))
    }

    @Test func offlineIsExplained() async throws {
        let store = BarcodeStore(try demoDependencies(catalog: FakeCatalog(error: .offline)))

        #expect(await store.find(code.digits) == nil)
        #expect(store.state == .failed(code, "Нет связи с базой товаров"))
    }
}
