import Foundation

/// Взвешивания за период: что написать над графиком и как его построить.
public struct WeightTrend: Sendable, Equatable {
    /// По порядку дней, хотя бы одно.
    public let records: [WeightRecord]
    public let latest: WeightRecord
    /// Разница последнего и первого. `nil`: взвешивание одно, сравнивать не с чем.
    public let change: Decimal?

    /// `nil`: взвешиваний нет.
    public init?(_ records: [WeightRecord]) {
        let records = records.sorted { $0.dayKey < $1.dayKey }
        guard let first = records.first, let latest = records.last else { return nil }
        self.records = records
        self.latest = latest
        change = records.count > 1 ? latest.kg - first.kg : nil
    }

    /// «+1,2 кг с 2 ноября»
    public var changeText: String? {
        guard let change, let first = records.first else { return nil }
        let sign = change > 0 ? "+" : change < 0 ? "−" : ""
        return "\(sign)\(abs(change).shortText) кг с \(first.dayKey.title)"
    }

    /// Границы графика с запасом в килограмм. От нуля рост на полкило был бы не виден,
    /// а без запаса стакан воды выглядел бы скачком.
    public var chartRange: ClosedRange<Double> {
        let values = records.map(\.kilograms)
        return ((values.min() ?? 0) - 1)...((values.max() ?? 0) + 1)
    }
}

extension WeightRecord {
    /// Для рисования. Считать в `Double` нельзя.
    public var kilograms: Double { NSDecimalNumber(decimal: kg).doubleValue }
}
