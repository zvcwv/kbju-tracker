/// Подписи для интерфейса и CSV, из docs/DESIGN.md.
extension FoodSource {
    public var title: String {
        switch self {
        case .label: "С этикетки"
        case .openFoodFacts: "Из базы Open Food Facts"
        case .aiEstimate: "Примерно"
        case .manual: "Вручную"
        default: rawValue
        }
    }
}

extension Meal {
    public var title: String {
        switch self {
        case .breakfast: "Завтрак"
        case .lunch: "Обед"
        case .dinner: "Ужин"
        case .snack: "Перекус"
        }
    }
}

extension AmountUnit {
    public var title: String {
        switch self {
        case .g: "г"
        case .ml: "мл"
        }
    }
}
