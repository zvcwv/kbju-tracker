import Foundation

/// Распознавание без сети: для тестов, превью и работы над экранами.
public struct FakeVision: FoodVision {
    public var photo: PhotoResult
    public var label: LabelResult
    public var text: TextResult
    public var error: VisionError?
    public var analysisID: UUID

    public init(
        photo: PhotoResult = .sample, label: LabelResult = .sample, text: TextResult = .sample,
        error: VisionError? = nil, analysisID: UUID = UUID()
    ) {
        self.photo = photo
        self.label = label
        self.text = text
        self.error = error
        self.analysisID = analysisID
    }

    public func analyzePhoto(
        _ image: PreparedImage, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<PhotoResult> {
        try answer(photo)
    }

    public func readLabel(
        _ image: PreparedImage
    ) async throws(VisionError) -> Analysis<LabelResult> {
        try answer(label)
    }

    public func parseText(
        _ text: String, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<TextResult> {
        try answer(self.text)
    }

    private func answer<Result>(_ result: Result) throws(VisionError) -> Analysis<Result> {
        if let error { throw error }
        return Analysis(id: analysisID, result: result)
    }
}

private let samplePer100 = Per100(kcal: 130, proteinG: 3, carbsG: 28, fatG: 0)

extension PhotoResult {
    public static let sample = PhotoResult(
        isFood: true,
        items: [
            PhotoItem(
                nameRu: "Рис", nameKo: "밥", nameEn: "Rice", grams: 200, gramsLow: 150,
                gramsHigh: 250, confidence: .high, fallbackPer100: samplePer100)
        ])
}

extension LabelResult {
    public static let sample = LabelResult(
        readable: true, productName: "Лапша", basis: .per100, unit: .g, basisAmount: 100,
        packageAmount: 120, kcal: 421, proteinG: 8, carbsG: 62, fatG: 14)
}

extension TextResult {
    public static let sample = TextResult(items: [
        TextItem(
            original: "рис 200 г", nameRu: "Рис", nameKo: "밥", nameEn: "Rice", grams: 200,
            gramsGuessed: false, fallbackPer100: samplePer100)
    ])
}
