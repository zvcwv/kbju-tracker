import Foundation
import Testing

@testable import KBJUCore

private let rice = Per100(kcal: 130, proteinG: dec("2.7"), carbsG: dec("28.2"), fatG: dec("0.3"))

func photoItem(
    _ name: String = "Рис", grams: Decimal = 200, low: Decimal = 150, high: Decimal = 250,
    per100: Per100 = Per100(kcal: 130, proteinG: 3, carbsG: 28, fatG: 0)
) -> PhotoItem {
    PhotoItem(
        nameRu: name, nameKo: nil, nameEn: "Rice", grams: grams, gramsLow: low, gramsHigh: high,
        confidence: .medium, fallbackPer100: per100)
}

struct NutritionLimitsTests {
    @Test(arguments: [
        ("900", "0", "0", "100", true), ("901", "0", "0", "100", false),
        ("400", "101", "0", "0", false), ("400", "50", "55", "0", true),
        ("400", "50", "50", "6", false), ("-1", "0", "0", "0", false),
    ])
    func limitsPer100(
        kcal: String, protein: String, carbs: String, fat: String, expected: Bool
    ) {
        let food = Per100(
            kcal: dec(kcal), proteinG: dec(protein), carbsG: dec(carbs), fatG: dec(fat))

        #expect(food.isPlausible == expected)
    }
}

struct PhotoChecksTests {
    @Test func goodAnswerPasses() throws {
        let result = PhotoResult(isFood: true, items: [photoItem()])

        #expect(try result.checked() == result)
    }

    @Test func namesAreCleanedAndRangeIsOrdered() throws {
        var item = photoItem("  Рис ", grams: dec("200.005"), low: 260, high: 150)
        item.nameKo = " "

        let checked = try PhotoResult(isFood: true, items: [item]).checked().items[0]

        #expect(checked.nameRu == "Рис")
        #expect(checked.nameKo == nil)
        #expect(checked.grams == dec("200.01"))
        #expect(checked.gramsLow == 150)
        #expect(checked.gramsHigh == 260)
    }

    @Test func gramsOutsideRangeStretchIt() throws {
        let item = photoItem(grams: 300, low: 100, high: 200)

        let checked = try PhotoResult(isFood: true, items: [item]).checked().items[0]

        #expect(checked.gramsHigh == 300)
    }

    @Test func impossibleNumbersAreRejected() {
        let impossible = [
            photoItem(""), photoItem(grams: 0), photoItem(grams: 3001),
            photoItem(per100: Per100(kcal: 5000, proteinG: 0, carbsG: 0, fatG: 0)),
        ]

        for item in impossible {
            #expect(throws: VisionError.badResponse) {
                try PhotoResult(isFood: true, items: [item]).checked()
            }
        }
        #expect(throws: VisionError.badResponse) {
            try PhotoResult(isFood: true, items: Array(repeating: photoItem(), count: 21)).checked()
        }
    }

    @Test func notFoodHasNoItems() throws {
        let result = PhotoResult(isFood: false, items: [photoItem()])

        #expect(try result.checked().items.isEmpty)
    }
}

struct ScaleWeightTests {
    @Test func dishesAreScaledToWeight() {
        let result = PhotoResult(
            isFood: true,
            items: [photoItem(grams: 200, low: 150, high: 250), photoItem("Кимчи", grams: 50)])

        let scaled = result.scaled(toTotalGrams: 500).items

        #expect(scaled.map(\.grams) == [400, 100])
        #expect(scaled[0].gramsLow == 300)
        #expect(scaled[0].gramsHigh == 500)
    }

    /// 100 г на три равных блюда: 33,33 три раза дали бы 99,99.
    @Test func sumIsExactAfterRounding() {
        let result = PhotoResult(
            isFood: true, items: ["А", "Б", "В"].map { photoItem($0, grams: 70) })

        let grams = result.scaled(toTotalGrams: 100).items.map(\.grams)

        #expect(grams.reduce(0, +) == 100)
    }

    /// Блюдо одно, вес известен точно. Диапазон больше не нужен.
    @Test func singleDishTakesExactWeight() {
        let item = PhotoResult(isFood: true, items: [photoItem()])
            .scaled(toTotalGrams: dec("187.5")).items[0]

        #expect(item.grams == dec("187.5"))
        #expect(item.gramsLow == dec("187.5"))
        #expect(item.gramsHigh == dec("187.5"))
    }

    @Test(arguments: [Decimal(0), -5, .nan])
    func wrongWeightIsIgnored(total: Decimal) {
        let result = PhotoResult(isFood: true, items: [photoItem()])

        #expect(result.scaled(toTotalGrams: total) == result)
    }
}

struct TextChecksTests {
    @Test func badItemIsRejected() {
        var item = TextResult.sample.items[0]
        item.grams = 0

        #expect(throws: VisionError.badResponse) { try TextResult(items: [item]).checked() }
    }

    /// Русский, корейский и смесь уходят в запрос без изменений и возвращаются блюдами.
    @Test(arguments: ["2 яйца, рис 200 г", "신라면 한 봉지", "2 яйца, рис 200 г и 신라면"])
    func messageReachesModelUnchanged(message: String) async throws {
        let probe = GeminiProbe(.http(200, fixture("gemini/text.json")))

        let items = try await probe.vision().parseText(message, frequentFoods: []).result.items

        let input = try #require(try probe.body()["input"] as? [[String: String]])
        #expect(input[1]["text"] == "Message: \(message)")
        #expect(items.map(\.nameKo) == [nil, "밥", "신라면"])
        #expect(items.map(\.gramsGuessed) == [true, false, true])
    }

    @Test(arguments: ["", "  \n "])
    func emptyMessageDoesNotSpendLimit(message: String) async throws {
        let probe = GeminiProbe()

        let items = try await probe.vision().parseText(message, frequentFoods: []).result.items

        #expect(items.isEmpty)
        #expect(probe.server.requests.isEmpty)
    }

    @Test func longMessageIsCut() async throws {
        let probe = GeminiProbe(.http(200, fixture("gemini/text.json")))

        _ = try await probe.vision()
            .parseText(String(repeating: "я", count: 5000), frequentFoods: [])

        let input = try #require(try probe.body()["input"] as? [[String: String]])
        #expect(input[1]["text"]?.count == "Message: ".count + 1000)
    }
}
