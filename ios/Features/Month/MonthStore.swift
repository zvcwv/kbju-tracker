import KBJUCore
import Observation

/// Календарь и итоги месяца.
@MainActor
@Observable
final class MonthStore {
    enum State: Equatable {
        case loading
        case loaded(MonthSummary)
        case failed(String)
    }

    private(set) var state = State.loading
    private(set) var month: MonthKey

    private let dependencies: Dependencies

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        month = dependencies.today.month
    }

    var today: DayKey { dependencies.today }

    /// Дальше текущего месяца еды ещё нет.
    var canShowNext: Bool { month < today.month }

    func load() {
        do {
            state = .loaded(try dependencies.diary.month(month))
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func showPrevious() {
        month = month.previous
        load()
    }

    func showNext() {
        guard canShowNext else { return }
        month = month.next
        load()
    }

    /// Завтрашний день пустой. Но запись из другого часового пояса может оказаться и там.
    func canOpen(_ day: MonthSummary.Day) -> Bool {
        day.day <= today || day.entryCount > 0
    }
}
