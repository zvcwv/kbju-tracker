import Foundation

/// Штрихкод товара с верной контрольной цифрой: опечатка не дойдёт до сети.
public struct Barcode: Hashable, Sendable, CustomStringConvertible {
    public let digits: String

    public var description: String { digits }

    public init?(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard [8, 12, 13, 14].contains(text.utf8.count),
            text.utf8.allSatisfy({ (48...57).contains($0) }), Self.hasValidCheckDigit(text)
        else { return nil }
        // UPC-A и EAN-13 это один товар. Сканер отдаёт его с нулём впереди.
        digits = text.count == 12 ? "0" + text : text
    }

    /// Справа налево веса 1, 3, 1, 3… Сумма должна делиться на 10.
    private static func hasValidCheckDigit(_ text: String) -> Bool {
        let sum = text.utf8.reversed().enumerated().reduce(0) { sum, item in
            sum + Int(item.element - 48) * (item.offset.isMultiple(of: 2) ? 1 : 3)
        }
        return sum.isMultiple(of: 10)
    }
}
