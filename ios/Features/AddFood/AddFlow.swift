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
    /// Снимок из очереди, с которым открыли окно.
    let queued: PhotoQueue.Item?
    var path: [Step] = []
    /// Снимок отложен или удалён, окно пора закрыть.
    private(set) var isFinished = false
    /// Почему не получилось отложить или удалить снимок.
    var queueError: String?
    private(set) var confirm: ConfirmStore?
    /// Снимок, с которого распознали еду. `nil`: её вписали или выбрали.
    private(set) var photo: PreparedImage?
    /// Где этот снимок был на экране.
    @ObservationIgnored var photoFrame: CGRect?

    private var work: Task<Void, Never>?
    private var hasOpenedAnswer = false

    init(_ start: AddStart, _ dependencies: Dependencies, day: DayKey? = nil) {
        self.day = day
        self.start = start
        self.dependencies = dependencies
        if case .pending(let item) = start { queued = item } else { queued = nil }
        switch start {
        case .food(let food): confirm = ConfirmStore([food], dependencies, day: day)
        case .entry(let entry): confirm = ConfirmStore(entry, dependencies)
        case .photo, .label, .barcode, .text, .pending: break
        }
    }

    /// Ответ по снимку из очереди уже есть: один раз проходим мимо кнопки «Распознать».
    /// Вернулся назад: экран остаётся на месте.
    func takesReadyAnswer() -> Bool {
        defer { hasOpenedAnswer = true }
        return !hasOpenedAnswer && queued?.isReady == true
    }

    /// Снимок подождёт связи на «Сегодня». Открытый из очереди остаётся под своим номером.
    func postpone(_ image: PreparedImage, _ kind: PendingPhoto.Kind, scaleGrams: Decimal? = nil) {
        let now = dependencies.now()
        let eatenAt = day?.moment(at: now, timeZone: dependencies.timeZone()) ?? now
        finish {
            try dependencies.queue.add(
                PendingPhoto(
                    id: queued?.id ?? UUID(), kind: kind, scaleGrams: scaleGrams,
                    eatenAt: queued?.photo.eatenAt ?? eatenAt),
                image)
        }
    }

    func deleteQueued() {
        guard let queued else { return }
        finish { try dependencies.queue.remove(queued.id) }
    }

    private func finish(_ change: () throws -> Void) {
        // Второе касание, пока окно уезжает, не должно поставить снимок в очередь ещё раз.
        guard !isFinished else { return }
        do {
            try change()
            isFinished = true
        } catch {
            queueError = error.localizedDescription
        }
    }

    private func confirmation(_ foods: [FoodSuggestion]) -> ConfirmStore {
        ConfirmStore(foods, dependencies, day: day, pending: queued?.photo)
    }

    /// Показывает найденное на экране подтверждения.
    func review(_ foods: [FoodSuggestion], photo: PreparedImage? = nil) {
        guard path.last != .confirm else { return }
        self.photo = photo
        confirm = confirmation(foods)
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
            confirm = confirmation([])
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
