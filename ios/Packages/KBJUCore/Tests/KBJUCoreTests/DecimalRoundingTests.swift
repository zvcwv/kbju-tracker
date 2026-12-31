import Foundation
import Testing

@testable import KBJUCore

/// Дробные числа в тестах создаём из строки: литерал 2.7 прошёл бы через Double.
func dec(_ text: String) -> Decimal {
    guard let value = Decimal(string: text) else { fatalError("Не число: \(text)") }
    return value
}

struct DecimalRoundingTests {
    @Test(arguments: [
        ("1.005", "1.01"), ("1.004", "1"), ("33.333333", "33.33"), ("0", "0"), ("250", "250"),
    ])
    func roundsToHundredths(input: String, expected: String) {
        #expect(dec(input).roundedToHundredths == dec(expected))
    }
}
