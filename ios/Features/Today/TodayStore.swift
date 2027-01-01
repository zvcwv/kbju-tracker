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
    private(set) var center: RingCenter
    private(set) var recent: [FoodSuggestion] = []
    /// Только что удалённая запись: её можно вернуть.
    private(set) var deleted: EntryRecord?
    private(set) var error: String?

    private let diary: any DiaryStore
    private let history: any FoodHistory
    /// Очередь видна только на сегодняшнем дне.
    private let queue: PhotoQueue?
    private let day: () -> DayKey

    init(
        diary: any DiaryStore, history: any FoodHistory, queue: PhotoQueue? = nil,
        center: RingCenter = .remaining, day: @escaping () -> DayKey
    ) {
        self.queue = queue
        self.center = center
        self.diary = diary
        self.history = history
        self.day = day
    }

    /// Вызывается при каждом показе экрана: могла смениться дата, цель или прийти импорт.
    func load() {
        do {
            state = .loaded(try diary.day(day()))
        } catch {
            state = .failed(error.localizedDescription)
        }
        // Недавнее это удобство: не прочиталось, день всё равно виден.
        recent = (try? history.recentFoods(limit: 8)) ?? []
        do {
            try queue?.load()
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Снимки, которые ждут связи или проверки.
    var pending: [PhotoQueue.Item] { queue?.items ?? [] }

    func text(for item: PhotoQueue.Item) -> String {
        queue?.text(for: item) ?? ""
    }

    func tapRing() {
        center = center.next
    }

    func delete(_ id: UUID) {
        guard case .loaded(let day) = state,
            let entry = day.entries.first(where: { $0.id == id })
        else { return }
        attempt {
            try diary.delete(id)
            deleted = entry
        }
    }

    func undoDelete() {
        guard let entry = deleted else { return }
        attempt {
            try diary.restore(entry.id)
            deleted = nil
        }
    }

    func forgetDeleted() {
        deleted = nil
    }

    func clearError() {
        error = nil
    }

    private func attempt(_ change: () throws -> Void) {
        do {
            try change()
            load()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
