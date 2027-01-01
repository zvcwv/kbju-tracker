import Foundation

/// Экран подтверждения без самого экрана: блюда, приём пищи и время до нажатия «Записать».
public struct MealDraft: Sendable, Equatable {
    public struct Dish: Sendable, Equatable, Identifiable {
        /// Что предложила модель, база или история. `nil`: блюдо вписали руками.
        private(set) var proposed: FoodSuggestion?
        /// Откуда взяты цифры до правки. После замены это новый продукт, а не предложенный.
        private var origin: FoodSuggestion
        public private(set) var food: FoodSuggestion
        /// Текст, а не число: пока человек печатает, поле бывает пустым.
        public var amountText: String
        /// Убранное блюдо остаётся в списке, чтобы его можно было вернуть.
        public var isRemoved = false

        public var id: UUID { food.id }

        init(_ food: FoodSuggestion, isProposed: Bool) {
            proposed = isProposed ? food : nil
            origin = food
            self.food = food
            amountText = food.grams.shortText
        }

        /// `nil`: в поле не число или невозможный вес.
        public var amount: Decimal? { checkedAmount(amountText) }

        public var total: Nutrition { food.per100.portion(grams: amount ?? 0) }

        /// Предупреждение о весе больше не нужно, когда вес поправили.
        public var warnings: [FoodWarning] {
            food.warnings.filter { $0 != .gramsGuessed || amount == origin.grams }
        }
    }

    public var dishes: [Dish]
    public var meal: Meal
    public var eatenAt: Date

    public init(_ foods: [FoodSuggestion], meal: Meal, eatenAt: Date) {
        dishes = foods.map { Dish($0, isProposed: true) }
        self.meal = meal
        self.eatenAt = eatenAt
    }

    public var visible: [Dish] { dishes.filter { !$0.isRemoved } }
    public var removed: [Dish] { dishes.filter(\.isRemoved) }
    public var total: Nutrition { visible.map(\.total).reduce(.zero, +) }
}

// MARK: Запись

extension MealDraft {
    /// Всё для `DiaryStore.confirm`: и то, что записать, и то, что убрали из предложенного.
    public func confirmed() throws(MealDraftError) -> [ConfirmedFood] {
        guard !visible.isEmpty else { throw .noDishes }
        var result: [ConfirmedFood] = []
        for dish in dishes {
            result.append(
                ConfirmedFood(
                    suggestion: dish.proposed,
                    draft: dish.isRemoved ? nil : try entryDraft(dish)))
        }
        return result
    }

    private func entryDraft(_ dish: Dish) throws(MealDraftError) -> EntryDraft {
        guard let amount = dish.amount else { throw .wrongAmount(dish.food.name) }
        var draft = dish.food.draft(meal: meal, eatenAt: eatenAt)
        draft.grams = amount
        return draft
    }
}

public enum MealDraftError: Error, Equatable, LocalizedError {
    case noDishes
    case wrongAmount(String)

    public var errorDescription: String? {
        switch self {
        case .noDishes: "Добавь хотя бы одно блюдо"
        case .wrongAmount(let name): "Проверь вес: \(name)"
        }
    }
}

// MARK: Граммы

extension MealDraft.Dish {
    /// Кнопки «−25 %» и «+25 %». Результат целый и остаётся в допустимых границах.
    public mutating func changeAmount(byPercent percent: Decimal) {
        guard let amount else { return }
        var exact = amount * (100 + percent) / 100
        var whole = Decimal()
        NSDecimalRound(&whole, &exact, 0, .plain)
        amountText = min(max(whole, 1), PortionLimits.maxAmount).shortText
    }

    /// Границы ползунка: от 5 г до двух предложенных порций, но не меньше 200 г. Пока палец
    /// ведёт ползунок, границы не меняются.
    public var sliderRange: ClosedRange<Double> {
        let double = NSDecimalNumber(decimal: origin.grams * 2).doubleValue
        let top = (double / 50).rounded(.up) * 50
        return 5...min(max(top, 200), NSDecimalNumber(decimal: PortionLimits.maxAmount).doubleValue)
    }

    /// Где стоит ползунок. Вес, вписанный руками, может быть за его краем.
    public var sliderValue: Double {
        let amount = NSDecimalNumber(decimal: amount ?? 0).doubleValue
        return min(max(amount, sliderRange.lowerBound), sliderRange.upperBound)
    }

    /// Ползунок ставит вес по 5 г: точнее пальцем не попасть.
    public mutating func slide(to value: Double) {
        let steps = Int((value / 5).rounded())
        amountText = Decimal(max(steps, 1) * 5).shortText
    }
}

// MARK: Правка

extension MealDraft.Dish {
    /// Поля формы для правки этого блюда.
    public var form: FoodForm {
        var form = FoodForm(food)
        form.amount = amountText
        return form
    }

    /// Переносит правку из формы. Цифры изменил человек: источник теперь он.
    /// Вернул прежние цифры: вернулся и прежний источник.
    public mutating func apply(_ values: FoodForm.Values) {
        if NameKey.make(values.name) != NameKey.make(food.name) { food.nameKo = nil }
        food.name = values.name
        food.unit = values.unit
        food.per100 = values.per100
        amountText = values.amount.shortText

        let isSame =
            values.per100 == origin.per100.roundedToHundredths && values.unit == origin.unit
        food.source = isSame ? origin.source : .manual
        food.sourceRef = isSame ? origin.sourceRef : nil
        food.warnings = isSame ? origin.warnings : values.warnings
    }
}

extension FoodForm.Values {
    var warnings: [FoodWarning] {
        (isKcalCalculated ? [.kcalCalculated] : [])
            + (per100.hasEnergyMismatch ? [.energyMismatch] : [])
    }
}

// MARK: Замена

extension MealDraft.Dish {
    /// Ставит вместо блюда другое из истории. Вес на тарелке остаётся прежним.
    public mutating func replace(with other: FoodSuggestion) {
        let isScan = food.origin == .barcode || food.origin == .label
        var new = other
        new.id = food.id
        new.grams = origin.grams
        new.analysisID = food.analysisID
        new.itemIndex = food.itemIndex
        new.gramsRange = food.gramsRange
        new.origin = isScan ? other.origin : food.origin
        // Иначе по штрихкоду лапши запомнился бы рис.
        if isScan { proposed = new }
        origin = new
        food = new
    }
}

// MARK: Своё блюдо

extension MealDraft {
    /// Добавляет блюдо, вписанное руками.
    public mutating func add(_ values: FoodForm.Values) {
        let food = FoodSuggestion(
            name: values.name, nameKo: nil, grams: values.amount, per100: values.per100,
            unit: values.unit, source: .manual, origin: .manual, warnings: values.warnings)
        dishes.append(Dish(food, isProposed: false))
    }

    /// Добавляет блюдо из истории.
    public mutating func add(_ food: FoodSuggestion) {
        dishes.append(Dish(food, isProposed: true))
    }
}

// MARK: Правка записи

extension MealDraft {
    /// Открывает уже сделанную запись. Номер прежний, поэтому второй записи не будет.
    public init(_ entry: EntryRecord) {
        let food = FoodSuggestion(
            id: entry.id, name: entry.name, nameKo: entry.nameKo, grams: entry.grams,
            per100: entry.per100, unit: entry.unit, source: entry.source,
            sourceRef: entry.sourceRef, origin: entry.origin, foodID: entry.foodID,
            warnings: entry.per100.hasEnergyMismatch ? [.energyMismatch] : [],
            analysisID: entry.analysisID)
        self.init([food], meal: entry.meal, eatenAt: entry.eatenAt)
    }

    /// Исправленная запись для `DiaryStore.save`.
    public func edited() throws(MealDraftError) -> EntryDraft {
        guard let dish = visible.first else { throw .noDishes }
        return try entryDraft(dish)
    }
}
