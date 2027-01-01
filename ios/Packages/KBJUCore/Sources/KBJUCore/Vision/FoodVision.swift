import Foundation

/// Распознавание еды. Экраны не знают, кто за протоколом: в версии 2 это будет свой сервер.
public protocol FoodVision: Sendable {
    func analyzePhoto(
        _ image: PreparedImage, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<PhotoResult>

    func readLabel(_ image: PreparedImage) async throws(VisionError) -> Analysis<LabelResult>

    func parseText(
        _ text: String, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<TextResult>
}

/// Ответ вместе с номером анализа. По номеру запись и исправление находят модель в журнале.
public struct Analysis<Result: Sendable & Equatable>: Sendable, Equatable {
    public var id: UUID
    public var result: Result

    public init(id: UUID, result: Result) {
        self.id = id
        self.result = result
    }
}

extension Analysis: Codable where Result: Codable {}

/// Снимок, готовый к отправке: сжатый и без EXIF. Сырое фото в `FoodVision` не передать.
public struct PreparedImage: Sendable, Equatable {
    public let jpeg: Data
    public let width: Int
    public let height: Int
}
