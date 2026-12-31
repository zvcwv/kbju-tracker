import Foundation

/// Откуда взяты цифры. Не `enum`: в версии 2 появятся новые источники, и старое приложение
/// должно прочитать их и сохранить как есть, а не упасть.
public struct FoodSource: RawRepresentable, Codable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let label = FoodSource(rawValue: "label")
    public static let openFoodFacts = FoodSource(rawValue: "off")
    public static let aiEstimate = FoodSource(rawValue: "ai_estimate")
    public static let manual = FoodSource(rawValue: "manual")
}

/// Каким способом добавили запись.
public enum EntryOrigin: String, Codable, Sendable, CaseIterable {
    case photo, label, barcode, text, recent, manual
}

public enum Meal: String, Codable, Sendable, CaseIterable {
    case breakfast, lunch, dinner, snack
}

/// То, что пользователь подтвердил на экране. Итоги, день и время правки ставит дневник.
public struct EntryDraft: Sendable, Equatable {
    public var id: UUID
    public var name: String
    public var nameKo: String?
    /// Количество в `unit`: у напитков это миллилитры.
    public var grams: Decimal
    public var unit: AmountUnit
    public var per100: Per100
    public var source: FoodSource
    public var sourceRef: String?
    public var origin: EntryOrigin
    public var meal: Meal
    public var eatenAt: Date
    public var foodID: UUID?
    public var analysisID: UUID?

    public init(
        id: UUID, name: String, nameKo: String? = nil, grams: Decimal, unit: AmountUnit = .g,
        per100: Per100, source: FoodSource, sourceRef: String? = nil, origin: EntryOrigin,
        meal: Meal,
        eatenAt: Date, foodID: UUID? = nil, analysisID: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.nameKo = nameKo
        self.grams = grams
        self.unit = unit
        self.per100 = per100
        self.source = source
        self.sourceRef = sourceRef
        self.origin = origin
        self.meal = meal
        self.eatenAt = eatenAt
        self.foodID = foodID
        self.analysisID = analysisID
    }

    /// Черновик для правки уже сделанной записи.
    public init(_ entry: EntryRecord) {
        self.init(
            id: entry.id, name: entry.name, nameKo: entry.nameKo, grams: entry.grams,
            unit: entry.unit,
            per100: entry.per100, source: entry.source, sourceRef: entry.sourceRef,
            origin: entry.origin, meal: entry.meal, eatenAt: entry.eatenAt,
            foodID: entry.foodID, analysisID: entry.analysisID)
    }
}

/// Запись дневника. КБЖУ в ней своё: правка продукта не меняет прошлые дни.
public struct EntryRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var nameKo: String?
    /// Количество в `unit`: у напитков это миллилитры.
    public var grams: Decimal
    public var unit: AmountUnit
    public var per100: Per100
    public var total: Nutrition
    public var source: FoodSource
    public var sourceRef: String?
    public var origin: EntryOrigin
    public var meal: Meal
    public var eatenAt: Date
    public var dayKey: DayKey
    public var foodID: UUID?
    public var analysisID: UUID?
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID, name: String, nameKo: String?, grams: Decimal, unit: AmountUnit, per100: Per100,
        total: Nutrition,
        source: FoodSource, sourceRef: String?, origin: EntryOrigin, meal: Meal, eatenAt: Date,
        dayKey: DayKey, foodID: UUID?, analysisID: UUID?, createdAt: Date, updatedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.nameKo = nameKo
        self.grams = grams
        self.unit = unit
        self.per100 = per100
        self.total = total
        self.source = source
        self.sourceRef = sourceRef
        self.origin = origin
        self.meal = meal
        self.eatenAt = eatenAt
        self.dayKey = dayKey
        self.foodID = foodID
        self.analysisID = analysisID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    /// Проверяет черновик и собирает запись. `previous` это прошлая версия, если запись правят.
    public init(
        draft: EntryDraft, previous: EntryRecord?, now: Date, timeZone: TimeZone
    ) throws(DiaryError) {
        if let previous, previous.deletedAt != nil { throw .notFound }

        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw .emptyName }
        guard !draft.grams.isNaN, draft.grams.roundedToHundredths > 0 else { throw .wrongGrams }
        guard draft.per100.isValid else { throw .wrongNutrition }

        let grams = draft.grams.roundedToHundredths
        let per100 = draft.per100.roundedToHundredths
        let nameKo = draft.nameKo?.trimmingCharacters(in: .whitespacesAndNewlines)
        let eatenAt = draft.eatenAt.roundedToMilliseconds
        let now = now.roundedToMilliseconds

        // Время еды не меняли: день остаётся прежним, даже если телефон уже в другом поясе.
        let dayKey: DayKey
        if let previous, previous.eatenAt == eatenAt {
            dayKey = previous.dayKey
        } else {
            dayKey = DayKey(date: eatenAt, timeZone: timeZone)
        }

        self.init(
            id: draft.id, name: name, nameKo: nameKo?.isEmpty == true ? nil : nameKo,
            grams: grams, unit: draft.unit, per100: per100, total: per100.portion(grams: grams),
            source: draft.source, sourceRef: draft.sourceRef, origin: draft.origin,
            meal: draft.meal, eatenAt: eatenAt, dayKey: dayKey, foodID: draft.foodID,
            analysisID: draft.analysisID, createdAt: previous?.createdAt ?? now, updatedAt: now,
            deletedAt: nil)
    }
}

public enum DiaryError: Error, Equatable, LocalizedError {
    case emptyName, wrongGrams, wrongNutrition, wrongGoal, wrongWeight, notFound

    public var errorDescription: String? {
        switch self {
        case .emptyName: "Впиши название"
        case .wrongGrams: "Граммы должны быть больше нуля"
        case .wrongNutrition: "Калории и БЖУ не могут быть меньше нуля"
        case .wrongGoal: "Проверь числа: калории от 1 до 20000, белок от 1 до 5000 г"
        case .wrongWeight: "Вес должен быть от 20 до 400 кг"
        case .notFound: "Запись не найдена. Возможно, её уже удалили."
        }
    }
}

extension Date {
    /// В бэкапе время пишется с точностью до миллисекунд. Храним так же, иначе после импорта
    /// та же запись казалась бы изменённой.
    public var roundedToMilliseconds: Date {
        Date(
            timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate * 1000).rounded() / 1000
        )
    }
}
