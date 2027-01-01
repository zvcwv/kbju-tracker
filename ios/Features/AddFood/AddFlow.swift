import Foundation
import KBJUCore
import Observation

/// Переходы внутри окна добавления. Экраны не знают, что откроется следующим.
@MainActor
@Observable
final class AddFlow {
    enum Step: Hashable {
        case confirm
        case label(Barcode?)
        case form(FormTarget)
        case settings
    }

    /// Куда попадёт блюдо из формы.
    enum FormTarget: Hashable {
        /// Ручной ввод вместо распознавания. Уже введённое переносится в форму.
        case manual(name: String, amount: String)
        /// Ещё одно блюдо на экране подтверждения.
        case newDish
        /// Правка блюда.
        case dish(UUID)
    }

    let start: AddStart
    let dependencies: Dependencies
    /// Прошлый день, в который добавляют еду. `nil`: сегодня.
    private let day: DayKey?
    var path: [Step] = []
    private(set) var confirm: ConfirmStore?
    /// Снимок, с которого распознали еду. `nil`: её вписали или выбрали.
    private(set) var photo: PreparedImage?
    /// Где этот снимок был на экране.
    @ObservationIgnored var photoFrame: CGRect?

    private var work: Task<Void, Never>?

    init(_ start: AddStart, _ dependencies: Dependencies, day: DayKey? = nil) {
        self.day = day
        self.start = start
        self.dependencies = dependencies
        switch start {
        case .food(let food): confirm = ConfirmStore([food], dependencies, day: day)
        case .entry(let entry): confirm = ConfirmStore(entry, dependencies)
        case .photo, .label, .barcode, .text: break
        }
    }

    /// Показывает найденное на экране подтверждения.
    func review(_ foods: [FoodSuggestion], photo: PreparedImage? = nil) {
        guard path.last != .confirm else { return }
        self.photo = photo
        confirm = ConfirmStore(foods, dependencies, day: day)
        path.append(.confirm)
    }

    func enterManually(name: String = "", amount: String = "") {
        path.append(.form(.manual(name: name, amount: amount)))
    }

    /// Поля формы при открытии.
    func form(for target: FormTarget) -> FoodForm {
        switch target {
        case .manual(let name, let amount): FoodForm(name: name, amount: amount)
        case .newDish: FoodForm()
        case .dish(let id): confirm?.draft.dishes.first { $0.id == id }?.form ?? FoodForm()
        }
    }

    /// Блюдо, вписанное руками.
    func submit(_ values: FoodForm.Values, for target: FormTarget) {
        guard isShowing(target) else { return }
        switch target {
        case .manual:
            confirm = ConfirmStore([], dependencies, day: day)
            confirm?.draft.add(values)
            photo = nil
            path.append(.confirm)
        case .newDish:
            confirm?.draft.add(values)
            path.removeLast()
        case .dish(let id):
            change(id) { $0.apply(values) }
            path.removeLast()
        }
    }

    /// Блюдо, выбранное в форме из истории.
    func pick(_ food: FoodSuggestion, for target: FormTarget) {
        guard isShowing(target) else { return }
        switch target {
        case .manual:
            review([food])
        case .newDish:
            confirm?.draft.add(food)
            path.removeLast()
        case .dish(let id):
            change(id) { $0.replace(with: food) }
            path.removeLast()
        }
    }

    /// Второе касание «Готово», пока форма уезжает, не должно добавить блюдо ещё раз.
    private func isShowing(_ target: FormTarget) -> Bool {
        path.last == .form(target)
    }

    private func change(_ id: UUID, _ edit: (inout MealDraft.Dish) -> Void) {
        guard let index = confirm?.draft.dishes.firstIndex(where: { $0.id == id }) else { return }
        if let store = confirm { edit(&store.draft.dishes[index]) }
    }

    /// Один запрос за раз. Закрыли окно: запрос отменяется.
    func run(_ operation: @escaping () async -> Void) {
        work?.cancel()
        work = Task { await operation() }
    }

    func stop() {
        work?.cancel()
        work = nil
    }
}
