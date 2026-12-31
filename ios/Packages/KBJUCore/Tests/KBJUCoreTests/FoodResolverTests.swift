import Foundation
import Testing

@testable import KBJUCore

/// Память в словаре: проверяем порядок поиска без базы.
@MainActor
final class StubMemory: FoodMemory {
    var foods: [String: RememberedFood] = [:]
    var barcodes: [Barcode: FoodRecord] = [:]

    func remembered(names: [String]) -> RememberedFood? {
        names.compactMap { foods[NameKey.make($0)] }.first
    }

    func remembered(barcode: Barcode) -> FoodRecord? { barcodes[barcode] }

    func cache(_ product: CatalogProduct) -> FoodRecord {
        let food = FoodRecord(product, id: UUID(), now: date("2027-01-01T00:00:00Z"))
        barcodes[product.barcode] = food
        return food
    }

    func add(_ name: String, kcal: Decimal, grams: Decimal, source: FoodSource = .label) -> UUID {
        let food = FoodRecord(
            id: UUID(), name: name, nameKo: nil, barcode: nil, basis: .g,
            per100: Per100(kcal: kcal, proteinG: 0, carbsG: kcal / 4, fatG: 0), packageAmount: nil,
            source: source, sourceRef: nil, updatedAt: date("2027-01-01T00:00:00Z"))
        foods[NameKey.make(name)] = RememberedFood(food: food, grams: grams)
        return food.id
    }
}

@MainActor
struct FoodResolverTests {
    private let memory = StubMemory()
    private let analysisID = UUID()

    private func resolver(_ catalog: FakeCatalog = FakeCatalog()) -> FoodResolver {
        FoodResolver(memory: memory, catalog: catalog)
    }

    @Test func historyBeatsEstimate() throws {
        let id = memory.add("рис", kcal: 140, grams: 180)
        let analysis = Analysis(id: analysisID, result: PhotoResult.sample)

        let food = try resolver().photo(analysis)[0]

        #expect(food.per100.kcal == 140)
        #expect(food.source == .label)
        #expect(food.foodID == id)
        // Вес берём с фото: сегодня порция могла быть другой.
        #expect(food.grams == 200)
        #expect(food.gramsRange == 150...250)
        #expect(food.analysisID == analysisID)
    }

    @Test func unknownFoodIsMarkedAsEstimate() throws {
        let food = try resolver().photo(Analysis(id: analysisID, result: .sample))[0]

        #expect(food.source == .aiEstimate)
        #expect(food.foodID == nil)
        #expect(food.per100.kcal == 130)
        #expect(food.origin == .photo)
    }

    @Test func koreanAndEnglishNamesAreSearchedToo() throws {
        _ = memory.add("밥", kcal: 150, grams: 210)

        #expect(try resolver().photo(Analysis(id: analysisID, result: .sample))[0].source == .label)
    }

    @Test func scaleWeightIsApplied() throws {
        let analysis = Analysis(id: analysisID, result: PhotoResult.sample)

        #expect(try resolver().photo(analysis, scaleGrams: 333)[0].grams == 333)
    }

    @Test func guessedGramsComeFromHistory() throws {
        _ = memory.add("рис", kcal: 140, grams: 180)
        var text = TextResult.sample
        text.items[0].gramsGuessed = true

        let food = try resolver().text(Analysis(id: analysisID, result: text))[0]

        #expect(food.grams == 180)
        #expect(food.warnings.isEmpty)
    }

    @Test func guessedGramsWithoutHistoryAreMarked() throws {
        var text = TextResult.sample
        text.items[0].gramsGuessed = true

        let food = try resolver().text(Analysis(id: analysisID, result: text))[0]

        #expect(food.grams == 200)
        #expect(food.warnings == [.gramsGuessed])
    }

    @Test func writtenGramsBeatHistory() throws {
        _ = memory.add("рис", kcal: 140, grams: 180)

        let food = try resolver().text(Analysis(id: analysisID, result: .sample))[0]

        #expect(food.grams == 200)
    }

    @Test func secondScanWorksWithoutNetwork() async throws {
        let code = CatalogProduct.sample.barcode

        guard case .found(let first) = try await resolver().barcode(code) else {
            Issue.record("Товар не найден")
            return
        }
        guard
            case .found(let second) = try await resolver(FakeCatalog(error: .offline)).barcode(code)
        else {
            Issue.record("Товар не запомнился")
            return
        }

        #expect(first.source == .openFoodFacts)
        #expect(first.grams == 120)
        #expect(first.barcode == code)
        #expect(second.foodID == first.foodID)
        #expect(second.per100 == first.per100)
    }

    @Test func missingProductAndFailureAreDifferent() async throws {
        let code = barcode("96385074")

        #expect(try await resolver().barcode(code) == .notFound)
        await #expect(throws: CatalogError.offline) {
            try await resolver(FakeCatalog(error: .offline)).barcode(code)
        }
    }

    @Test func labelBecomesSuggestion() throws {
        guard case .ready(let label) = LabelResult.sample.reading() else {
            Issue.record("Этикетка не разобрана")
            return
        }
        let code = barcode("96385074")

        let food = try #require(
            resolver().label(label, analysisID: analysisID, barcode: code))

        #expect(food.source == .label)
        #expect(food.grams == 120)
        #expect(food.barcode == code)

        var incomplete = label
        incomplete.fatG = nil
        #expect(resolver().label(incomplete, analysisID: analysisID, barcode: nil) == nil)
    }

    @Test func suggestionBecomesDraft() throws {
        let food = try resolver().photo(Analysis(id: analysisID, result: .sample))[0]
        let moment = date("2027-01-01T12:00:00+09:00")

        let draft = food.draft(meal: .lunch, eatenAt: moment)

        #expect(draft.id == food.id)
        #expect(draft.source == .aiEstimate)
        #expect(draft.analysisID == analysisID)
        #expect(draft.grams == 200)
        #expect(food.total.kcal == 260)
    }
}

struct DrinkTests {
    /// 250 мл молока не должны стать «250 г».
    @Test func millilitresReachTheDraft() {
        var product = CatalogProduct.sample
        product.unit = .ml
        let food = FoodRecord(product, id: UUID(), now: date("2027-01-01T00:00:00Z"))

        let draft = FoodSuggestion(food, grams: 250, origin: .barcode)
            .draft(meal: .snack, eatenAt: date("2027-01-01T00:00:00Z"))

        #expect(draft.unit == .ml)
        #expect(draft.unit.title == "мл")
    }
}

struct NameKeyTests {
    @Test(arguments: [
        ("  Рис   Варёный ", "рис вареный"), ("РИС", "рис"), ("신라면", "신라면"),
        ("신라면", "신라면"), ("Кока-Кола, 0.5", "кока кола 0 5"), ("...", ""),
    ])
    func normalization(input: String, expected: String) {
        #expect(NameKey.make(input) == expected)
    }
}

struct FoodLearningTests {
    private let now = date("2027-01-01T00:00:00Z")

    private func alias(_ recent: [Decimal]) -> AliasRecord {
        AliasRecord(
            id: UUID(), alias: "рис", foodID: UUID(), defaultGrams: 100, recentGrams: recent,
            uses: 3, lastUsedAt: .distantPast, updatedAt: .distantPast)
    }

    @Test func defaultPortionIsMedianOfLastFive() {
        let foodID = UUID()

        let updated = alias([500, 100, 200, 300, 150]).used(foodID: foodID, grams: 250, now: now)

        // 500 вытеснен, остались 100, 150, 200, 250, 300.
        #expect(updated.recentGrams == [100, 200, 300, 150, 250])
        #expect(updated.defaultGrams == 200)
        #expect(updated.uses == 4)
        #expect(updated.foodID == foodID)
        #expect(updated.lastUsedAt == now)
        #expect(updated.updatedAt == now)
    }

    @Test func medianOfEvenCountIsAverage() {
        #expect(
            alias([100]).used(foodID: UUID(), grams: 151, now: now).defaultGrams == dec("125.5"))
    }

    @Test func correctionIsWrittenOnlyForChanges() throws {
        let analysisID = UUID()
        let food = FoodSuggestion(
            name: "Рис", nameKo: nil, grams: 200,
            per100: Per100(
                kcal: 130, proteinG: 3, carbsG: 28, fatG: 0), unit: .g, source: .aiEstimate,
            origin: .photo, analysisID: analysisID, itemIndex: 2)
        var draft = food.draft(meal: .lunch, eatenAt: now)

        #expect(CorrectionRecord(suggestion: food, draft: draft, now: now) == nil)

        draft.grams = 150
        let edited = try #require(CorrectionRecord(suggestion: food, draft: draft, now: now))
        #expect(edited.analysisID == analysisID)
        #expect(edited.itemIndex == 2)
        #expect(edited.predictedJSON.contains(#""grams":200"#))
        #expect(edited.finalJSON.contains(#""grams":150"#))

        let removed = try #require(CorrectionRecord(suggestion: food, draft: nil, now: now))
        #expect(removed.finalJSON == "null")

        var fromHistory = food
        fromHistory.analysisID = nil
        #expect(CorrectionRecord(suggestion: fromHistory, draft: nil, now: now) == nil)
    }
}
