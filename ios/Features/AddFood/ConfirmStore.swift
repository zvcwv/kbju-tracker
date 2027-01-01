import KBJUCore
import Observation

/// Экран подтверждения: новые блюда или правка одной записи.
@MainActor
@Observable
final class ConfirmStore {
    var draft: MealDraft
    private(set) var error: String?
    /// `nil`: записываем новую еду.
    let entry: EntryRecord?

    private let diary: any DiaryStore
    /// Снимок из очереди, с которого эта еда.
    private let pending: PendingPhoto?

    /// `day`: прошлый день, за который записывают еду. `nil`: сегодня.
    /// Еда со снимка из очереди записывается за то время, когда её сняли.
    init(
        _ foods: [FoodSuggestion], _ dependencies: Dependencies, day: DayKey? = nil,
        pending: PendingPhoto? = nil
    ) {
        let now = dependencies.now()
        let timeZone = dependencies.timeZone()
        let eatenAt = pending?.eatenAt ?? day?.moment(at: now, timeZone: timeZone) ?? now
        draft = MealDraft(
            foods, meal: .suggested(at: eatenAt, timeZone: timeZone), eatenAt: eatenAt)
        entry = nil
        self.pending = pending
        diary = dependencies.diary
    }

    init(_ entry: EntryRecord, _ dependencies: Dependencies) {
        draft = MealDraft(entry)
        self.entry = entry
        pending = nil
        diary = dependencies.diary
    }

    /// `true`: всё в дневнике, экран можно закрыть.
    func save() -> Bool {
        do {
            if entry == nil {
                try diary.confirm(draft.confirmed(), pending: pending?.id)
            } else {
                try diary.save(draft.edited())
            }
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }
}
