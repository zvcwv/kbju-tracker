import Foundation

struct EvalReport {
    struct Share: Equatable {
        var correct = 0
        var total = 0

        mutating func add(_ isCorrect: Bool) {
            total += 1
            if isCorrect { correct += 1 }
        }

        var percent: String {
            total == 0 ? "нет данных" : "\(correct * 100 / total) % (\(correct) из \(total))"
        }
    }

    var done = 0
    var failed = 0
    var labelFields = Share()
    var dishes = Share()
    /// Доля ошибки в весе: 0,2 это 20 %.
    var gramsErrors: [Decimal] = []
    var stoppedByLimit = false

    var summary: String {
        let error =
            gramsErrors.isEmpty
            ? "нет данных"
            : "\(percent(gramsErrors.reduce(0, +) / Decimal(gramsErrors.count))) %"
        var lines = [
            "Проверено: \(done), не получилось: \(failed)",
            "Поля этикетки верны: \(labelFields.percent), порог 95 %",
            "Главное блюдо верно: \(dishes.percent), порог 85 %",
            "Средняя ошибка граммов: \(error), порог 30 %",
        ]
        if stoppedByLimit { lines.append("Лимит на сегодня кончился, остальное не проверено.") }
        return lines.joined(separator: "\n")
    }

    private func percent(_ share: Decimal) -> Int {
        Int((NSDecimalNumber(decimal: share).doubleValue * 100).rounded())
    }
}
