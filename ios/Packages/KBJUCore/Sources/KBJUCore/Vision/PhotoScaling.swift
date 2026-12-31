import Foundation

extension PhotoResult {
    /// Подгоняет граммы блюд под вес с кухонных весов, доли блюд остаются прежними.
    public func scaled(toTotalGrams total: Decimal) -> PhotoResult {
        let sum = items.map(\.grams).reduce(0, +)
        guard !total.isNaN, total > 0, sum > 0 else { return self }

        var result = self
        for index in items.indices {
            func scale(_ grams: Decimal) -> Decimal {
                (grams * total / sum).roundedToHundredths
            }
            result.items[index].grams = scale(items[index].grams)
            result.items[index].gramsLow = scale(items[index].gramsLow)
            result.items[index].gramsHigh = scale(items[index].gramsHigh)
        }

        // Остаток округления отдаём самому большому блюду, чтобы сумма сошлась с весами.
        let rest = total.roundedToHundredths - result.items.map(\.grams).reduce(0, +)
        if let biggest = result.items.indices.max(by: {
            result.items[$0].grams < result.items[$1].grams
        }) {
            result.items[biggest].grams += rest
        }
        if result.items.count == 1 {
            result.items[0].gramsLow = result.items[0].grams
            result.items[0].gramsHigh = result.items[0].grams
        }
        return result
    }
}
