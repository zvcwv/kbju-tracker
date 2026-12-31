import Foundation
import KBJUCore
import Observation

@MainActor
@Observable
final class TodayStore {
    enum State: Equatable {
        case loading
        case loaded(DaySummary)
        case failed(String)
    }

    private(set) var state = State.loading
    private(set) var center = RingCenter.remaining

    private let diary: any DiaryStore
    private let today: () -> DayKey

    init(diary: any DiaryStore, today: @escaping () -> DayKey) {
        self.diary = diary
        self.today = today
    }

    /// Вызывается при каждом показе экрана: могла смениться дата, цель или прийти импорт.
    func load() {
        do {
            state = .loaded(try diary.day(today()))
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func tapRing() {
        center = center.next
    }
}
