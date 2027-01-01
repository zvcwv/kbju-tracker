import KBJUCore

/// С чего начинается добавление или правка еды.
enum AddStart: Identifiable {
    case photo, label, barcode, text
    /// Блюдо из «Недавнего»: сразу на подтверждение.
    case food(FoodSuggestion)
    /// Правка записи дневника.
    case entry(EntryRecord)
    /// Снимок из очереди.
    case pending(PhotoQueue.Item)

    /// Кнопки меню «+», снизу вверх самая частая ближе к пальцу.
    static let menu: [AddStart] = [.text, .barcode, .label, .photo]

    var id: String {
        switch self {
        case .photo: "photo"
        case .label: "label"
        case .barcode: "barcode"
        case .text: "text"
        case .food(let food): "food-\(food.id)"
        case .entry(let entry): "entry-\(entry.id)"
        case .pending(let item): "pending-\(item.id)"
        }
    }

    var title: String {
        switch self {
        case .photo: "Фото еды"
        case .label: "Этикетка"
        case .barcode: "Штрихкод"
        case .text: "Текст и недавнее"
        case .food: "Проверь и запиши"
        case .entry: "Запись"
        case .pending(let item): item.photo.kind == .photo ? "Фото еды" : "Этикетка"
        }
    }

    var icon: String {
        switch self {
        case .photo: "camera"
        case .label: "text.viewfinder"
        case .barcode: "barcode.viewfinder"
        case .text: "text.bubble"
        case .food, .entry: "fork.knife"
        case .pending(let item): item.photo.kind == .photo ? "camera" : "text.viewfinder"
        }
    }
}
