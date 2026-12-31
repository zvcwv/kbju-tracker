import Foundation

/// Схема следит за формой ответа, а за смыслом следим мы. Границы из docs/AI_FOOD.md.
extension Per100 {
    public var isPlausible: Bool {
        isValid && kcal <= 900 && proteinG <= 100 && carbsG <= 100 && fatG <= 100
            && proteinG + carbsG + fatG <= 105
    }
}

enum PortionLimits {
    static let grams: ClosedRange<Decimal> = 1...3000
    /// Больше человек за раз не съест: это опечатка.
    static let maxAmount: Decimal = 5000
    static let maxItems = 20
    static let maxNameLength = 100
}

/// Ответ модели, который проверяет себя сам. Невозможное число: весь ответ отклоняется,
/// потому что молча выбросить блюдо хуже, чем попросить повторить.
protocol CheckedResult: Decodable {
    func checked() throws(VisionError) -> Self
}

extension PhotoResult: CheckedResult {
    func checked() throws(VisionError) -> PhotoResult {
        guard isFood else { return PhotoResult(isFood: false, items: []) }
        guard items.count <= PortionLimits.maxItems else { throw .badResponse }
        var result = self
        for index in items.indices {
            var item = items[index]
            item.nameRu = try checkedName(item.nameRu)
            item.nameKo = cleanedName(item.nameKo)
            item.grams = try checkedGrams(item.grams)
            try check(item.fallbackPer100)
            item.fallbackPer100 = item.fallbackPer100.roundedToHundredths
            let range = [item.gramsLow, item.gramsHigh, item.grams]
                .filter { !$0.isNaN && $0 > 0 }.map(\.roundedToHundredths)
            item.gramsLow = range.min() ?? item.grams
            item.gramsHigh = range.max() ?? item.grams
            result.items[index] = item
        }
        return result
    }
}

extension TextResult: CheckedResult {
    func checked() throws(VisionError) -> TextResult {
        guard items.count <= PortionLimits.maxItems else { throw .badResponse }
        var result = self
        for index in items.indices {
            var item = items[index]
            item.nameRu = try checkedName(item.nameRu)
            item.nameKo = cleanedName(item.nameKo)
            item.grams = try checkedGrams(item.grams)
            try check(item.fallbackPer100)
            item.fallbackPer100 = item.fallbackPer100.roundedToHundredths
            result.items[index] = item
        }
        return result
    }
}

extension LabelResult: CheckedResult {
    /// Числа этикетки проверяет `reading()`: там сомнение превращается в вопрос пользователю.
    func checked() -> LabelResult { self }
}

private func checkedName(_ name: String) throws(VisionError) -> String {
    guard let name = cleanedName(name) else { throw .badResponse }
    return name
}

func cleanedName(_ name: String?) -> String? {
    let name = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return name.isEmpty ? nil : String(name.prefix(PortionLimits.maxNameLength))
}

private func checkedGrams(_ grams: Decimal) throws(VisionError) -> Decimal {
    guard !grams.isNaN, PortionLimits.grams.contains(grams) else { throw .badResponse }
    return grams.roundedToHundredths
}

private func check(_ per100: Per100) throws(VisionError) {
    guard per100.isPlausible else { throw .badResponse }
}
