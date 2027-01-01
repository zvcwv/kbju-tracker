import Charts
import KBJUCore
import SwiftUI

/// Взвешивания точками и линией.
struct WeightChart: View {
    let trend: WeightTrend
    let days: ClosedRange<DayKey>

    var body: some View {
        Chart(trend.records) { record in
            LineMark(x: .value("День", date(record.dayKey)), y: .value("Кг", record.kilograms))
            PointMark(x: .value("День", date(record.dayKey)), y: .value("Кг", record.kilograms))
                .symbolSize(24)
        }
        .foregroundStyle(Theme.ink)
        .chartXScale(domain: date(days.lowerBound)...date(days.upperBound))
        .chartYScale(domain: trend.chartRange)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(DayKey(date: date, timeZone: .gmt).shortTitle)
                    }
                }
            }
        }
        .frame(height: 180)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("График веса")
        .accessibilityValue(
            trend.records.map { "\($0.dayKey.title) \($0.kg.shortText)" }
                .suffix(5).joined(separator: ", "))
    }

    /// Графику нужна дата. День везде берётся в одном поясе, поэтому не съезжает.
    private func date(_ day: DayKey) -> Date {
        day.moment(at: Date(timeIntervalSince1970: 0), timeZone: .gmt)
    }
}
