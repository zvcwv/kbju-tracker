import Foundation
import KBJUCore

@testable import KBJU

/// Поддельная сборка, в которой можно подменить распознавание и базу товаров.
@MainActor
func demoDependencies(
    _ demo: Demo = .empty, vision: any FoodVision = FakeVision(), catalog: FakeCatalog? = nil
) throws -> Dependencies {
    var result = try demo.dependencies()
    result.vision = { vision }
    if let store = result.diary as? LocalDiaryStore {
        let (now, timeZone) = (result.now, result.timeZone)
        result.queue = PhotoQueue(
            store: store,
            folder: PhotoFolder(.temporaryDirectory.appending(path: UUID().uuidString)),
            vision: { vision }, frequentFoods: { [] }, now: now, timeZone: timeZone)
    }
    if let catalog, let store = result.diary as? LocalDiaryStore {
        result.resolver = FoodResolver(memory: store, catalog: catalog)
    }
    return result
}

/// Считает запросы: каждый тратит бесплатный лимит.
actor CountingVision: FoodVision {
    private(set) var requests = 0

    func analyzePhoto(
        _ image: PreparedImage, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<PhotoResult> {
        requests += 1
        return Analysis(id: UUID(), result: .sample)
    }

    func readLabel(_ image: PreparedImage) async throws(VisionError) -> Analysis<LabelResult> {
        requests += 1
        return Analysis(id: UUID(), result: .sample)
    }

    func parseText(
        _ text: String, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<TextResult> {
        requests += 1
        return Analysis(id: UUID(), result: .sample)
    }
}

/// Картинка 2×2 точки.
let onePhoto =
    Data(
        base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGP8z8DAwMDAxAADCBYDAwAUHwEDz4d5WQAAAABJRU5ErkJggg=="
    ) ?? Data()
