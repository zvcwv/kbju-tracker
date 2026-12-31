import Foundation

extension Decimal {
    /// До сотых: точнее весы и этикетки не бывают.
    public var roundedToHundredths: Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(&result, &source, 2, .plain)
        return result
    }
}
