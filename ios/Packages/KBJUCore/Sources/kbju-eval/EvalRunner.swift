import Foundation
import KBJUCore

struct EvalRunner: Sendable {
    let vision: any FoodVision
    let image: @Sendable (String) -> Data?
    /// Между запросами: у бесплатного тарифа есть лимит в минуту.
    let pause: @Sendable () async -> Void
    let print: @Sendable (String) -> Void

    func run(_ cases: [EvalCase]) async -> EvalReport {
        var report = EvalReport()
        for (index, item) in cases.enumerated() {
            if index > 0 { await pause() }
            do {
                try await check(item, &report)
                report.done += 1
                print("\(item.id): готово")
            } catch VisionError.dailyLimit {
                report.stoppedByLimit = true
                break
            } catch {
                report.failed += 1
                print("\(item.id): не получилось, \(error)")
            }
        }
        return report
    }

    private func check(_ item: EvalCase, _ report: inout EvalReport) async throws {
        let expected = item.expected
        switch item.kind {
        case .photo:
            let items = try await vision.analyzePhoto(photo(item), frequentFoods: []).result.items
            score(items.map { ([$0.nameRu, $0.nameKo, $0.nameEn], $0.grams) }, expected, &report)
        case .text:
            let items = try await vision.parseText(item.text ?? "", frequentFoods: []).result.items
            score(items.map { ([$0.nameRu, $0.nameKo, $0.nameEn], $0.grams) }, expected, &report)
        case .label:
            let label = try await vision.readLabel(photo(item)).result
            if let basis = expected.basis { report.labelFields.add(label.basis.rawValue == basis) }
            let fields = [
                (expected.kcal, label.kcal), (expected.proteinG, label.proteinG),
                (expected.carbsG, label.carbsG), (expected.fatG, label.fatG),
            ]
            for (right, answer) in fields where right != nil {
                report.labelFields.add(right == answer)
            }
        }
    }

    /// Главное блюдо: самое тяжёлое.
    private func score(
        _ items: [(names: [String?], grams: Decimal)], _ expected: EvalExpected,
        _ report: inout EvalReport
    ) {
        if let names = expected.names {
            let right = Set(names.map(NameKey.make))
            let main = items.max { $0.grams < $1.grams }
            let answer = (main?.names ?? []).compactMap(\.self).map(NameKey.make)
            report.dishes.add(answer.contains { right.contains($0) })
        }
        if let grams = expected.grams, grams > 0 {
            let answer = items.map(\.grams).reduce(0, +)
            report.gramsErrors.append(abs(answer - grams) / grams)
        }
    }

    private func photo(_ item: EvalCase) throws -> PreparedImage {
        guard let file = item.file, let data = image(file) else { throw MissingPhoto() }
        return try ImagePreparation.prepare(data)
    }
}

struct MissingPhoto: Error, CustomStringConvertible {
    var description: String { "нет файла в eval/photos" }
}
