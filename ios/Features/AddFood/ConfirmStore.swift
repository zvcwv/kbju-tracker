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

    /// `day`: прошлый день, за который записывают еду. `nil`: сегодня.
    init(_ foods: [FoodSuggestion], _ dependencies: Dependencies, day: DayKey? = nil) {
        let now = dependencies.now()
        let timeZone = dependencies.timeZone()
        draft = MealDraft(
            foods, meal: .suggested(at: now, timeZone: timeZone),
            eatenAt: day?.moment(at: now, timeZone: timeZone) ?? now)
        entry = nil
        diary = dependencies.diary
    }

    init(_ entry: EntryRecord, _ dependencies: Dependencies) {
        draft = MealDraft(entry)
        self.entry = entry
        diary = dependencies.diary
    }

    /// `true`: всё в дневнике, экран можно закрыть.
    func save() -> Bool {
        do {
            if entry == nil {
                try diary.confirm(draft.confirmed())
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
