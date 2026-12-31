import Foundation
import KBJUCore
import Observation

@MainActor
@Observable
final class GoalStore {
    var kcal = ""
    var protein = ""
    var carbs = ""
    var fat = ""
    private(set) var error: String?

    private let diary: any DiaryStore
    private let today: () -> DayKey

    init(diary: any DiaryStore, today: @escaping () -> DayKey) {
        self.diary = diary
        self.today = today
    }

    func load() {
        do {
            let goal = try diary.day(today()).goal
            kcal = goal.kcal.shortText
            protein = goal.proteinG.shortText
            carbs = goal.carbsG.shortText
            fat = goal.fatG.shortText
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// `true`: цель сохранена, экран можно закрыть.
    func save() -> Bool {
        guard let kcal = Decimal(userText: kcal), let protein = Decimal(userText: protein),
            let carbs = Decimal(userText: carbs), let fat = Decimal(userText: fat)
        else {
            error = "Впиши число в каждое поле"
            return false
        }
        do {
            try diary.setGoal(
                Nutrition(kcal: kcal, proteinG: protein, carbsG: carbs, fatG: fat))
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }
}
