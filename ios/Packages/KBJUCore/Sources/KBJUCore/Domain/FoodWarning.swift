/// Что насторожило в цифрах. Это не ошибка: запись сделать можно.
public enum FoodWarning: String, Codable, Sendable, CaseIterable {
    case energyMismatch = "energy_mismatch"
    case gramsGuessed = "grams_guessed"
    case labelPartlyUnreadable = "label_partly_unreadable"
    case kcalCalculated = "kcal_calculated"
    case nutritionIncomplete = "nutrition_incomplete"

    public var text: String {
        switch self {
        case .energyMismatch: "Ккал не сходятся с БЖУ, проверь цифры"
        case .gramsGuessed: "Вес не указан, взята обычная порция"
        case .labelPartlyUnreadable: "Часть цифр не прочиталась, впиши их сам"
        case .kcalCalculated: "Ккал посчитаны по БЖУ"
        case .nutritionIncomplete: "В базе нет углеводов или жиров, там стоит 0"
        }
    }
}
