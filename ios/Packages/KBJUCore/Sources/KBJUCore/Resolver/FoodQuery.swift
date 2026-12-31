import Foundation

/// Последнее блюдо из набранного текста: по нему ищем совпадения в истории, пока человек печатает.
/// «2 яйца, рис 200 г» → «рис», 200.
public struct FoodQuery: Sendable, Equatable {
    public let name: String
    /// Вес, если он указан с единицей. Просто «2» это штуки, а не граммы.
    public let amount: Decimal?

    public init(_ text: String) {
        // Запятая внутри числа («30,5») блюда не разделяет.
        let last =
            text.split(separator: /[;\n+]|,(?!\d)|\sи\s/, omittingEmptySubsequences: false).last
            ?? ""
        let weight = /(\d+(?:[.,]\d+)?)\s*(?:граммов|грамм|гр|г|мл|g|ml)(?!\p{L})/
        amount = last.firstMatch(of: weight).flatMap { checkedAmount(String($0.1)) }
        name = last.replacing(weight, with: " ")
            .replacing(/\d+(?:[.,]\d+)?/, with: " ")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
