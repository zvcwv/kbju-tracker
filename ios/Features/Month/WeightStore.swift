import Foundation
import KBJUCore
import Observation

/// Вес: график, подсказка по цели и новое взвешивание.
@MainActor
@Observable
final class WeightStore {
    private(set) var trend: WeightTrend?
    private(set) var advice = GoalAdvice.notEnoughData
    private(set) var suggestedKcal: Decimal?
    /// Не прочитался дневник.
    private(set) var loadError: String?
    /// Не записалось взвешивание.
    private(set) var saveError: String?

    private let dependencies: Dependencies

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    var now: Date { dependencies.now() }
    var timeZone: TimeZone { dependencies.timeZone() }

    /// Дни на графике. Меньше двух недель растянулись бы на весь экран.
    var chartDays: ClosedRange<DayKey> {
        let today = dependencies.today
        let twoWeeks = today.adding(days: -13)
        let first = trend?.records.first?.dayKey ?? twoWeeks
        return min(first, twoWeeks)...max(today, trend?.latest.dayKey ?? today)
    }

    func load() {
        do {
            let today = dependencies.today
            trend = WeightTrend(
                try dependencies.diary.weights(from: today.adding(days: -89), to: today))
            advice = try dependencies.diary.goalAdvice()
            suggestedKcal = advice.suggestedKcal(
                from: try dependencies.diary.day(today).goal.kcal)
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    /// `true`: вес записан, окно можно закрыть.
    func save(_ text: String, on date: Date) -> Bool {
        guard let kg = Decimal(userText: text) else {
            saveError = "Впиши вес числом, например 70,5"
            return false
        }
        do {
            try dependencies.diary.setWeight(
                kg, on: DayKey(date: date, timeZone: dependencies.timeZone()))
            saveError = nil
            load()
            return true
        } catch {
            saveError = error.localizedDescription
            return false
        }
    }

    func clearSaveError() {
        saveError = nil
    }
}
