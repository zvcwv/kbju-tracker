import Foundation

/// Превращает бэкап в файл и обратно. Чтение проверяет весь файл до первой записи в базу.
public enum BackupCodec {
    public static func fileName(for day: DayKey) -> String {
        "kbju-backup-\(day).json"
    }

    public static func encode(_ backup: Backup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(BackupDate.text(from: date))
        }
        return try encoder.encode(backup)
    }

    public static func decode(_ data: Data) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let date = BackupDate.date(from: text) else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "Не дата: \(text)")
            }
            return date
        }

        // Сначала только заголовок: у новой версии остальное может выглядеть иначе.
        guard let header = try? decoder.decode(Header.self, from: data),
            header.format == Backup.formatName
        else { throw BackupError.notBackup }
        guard header.formatVersion <= Backup.currentVersion else { throw BackupError.newerVersion }

        let backup: Backup
        do {
            backup = try decoder.decode(Backup.self, from: data)
        } catch let error as DecodingError {
            throw BackupError.damaged(error.place)
        }
        try validate(backup)
        return backup
    }

    private struct Header: Decodable {
        let format: String
        let formatVersion: Int
    }

    private static func validate(_ backup: Backup) throws(BackupError) {
        func check(_ isValid: Bool, _ place: String) throws(BackupError) {
            if !isValid { throw .damaged(place) }
        }

        for entry in backup.entries {
            let place = "запись «\(entry.name)» за \(entry.dayKey)"
            try check(!entry.name.isEmpty, place)
            try check(entry.grams > 0 && entry.per100.isValid && entry.total.isValid, place)
        }
        for goal in backup.goals {
            try check(GoalRecord.isValid(goal.target), "цель с \(goal.validFrom)")
        }
        for food in backup.foods {
            try check(!food.name.isEmpty && food.per100.isValid, "продукт «\(food.name)»")
        }
        for weight in backup.weights {
            try check(WeightRecord.isValid(kg: weight.kg), "вес за \(weight.dayKey)")
        }
        let foodIDs = Set(backup.foods.map(\.id))
        for alias in backup.aliases {
            let place = "название «\(alias.alias)»"
            try check(!alias.alias.isEmpty && alias.defaultGrams > 0, place)
            try check(foodIDs.contains(alias.foodID), place)
        }

        try check(hasNoRepeats(backup.entries.map(\.id)), "повторяются записи")
        try check(hasNoRepeats(backup.goals.map(\.validFrom)), "повторяются цели")
        try check(hasNoRepeats(backup.foods.map(\.id)), "повторяются продукты")
        try check(hasNoRepeats(backup.aliases.map(\.alias)), "повторяются названия")
        try check(hasNoRepeats(backup.weights.map(\.dayKey)), "повторяется вес")
        try check(hasNoRepeats(backup.corrections.map(\.id)), "повторяются исправления")
    }

    private static func hasNoRepeats<Key: Hashable>(_ keys: [Key]) -> Bool {
        Set(keys).count == keys.count
    }
}

/// Время в ISO 8601 с миллисекундами, всегда в UTC (`Z`).
enum BackupDate {
    private static let withMilliseconds = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let wholeSeconds = Date.ISO8601FormatStyle()

    static func text(from date: Date) -> String {
        // Форматирование отбрасывает лишние знаки, и .123 могло бы стать .122.
        // Четверть миллисекунды сверху от этого защищает.
        date.roundedToMilliseconds.addingTimeInterval(0.00025).formatted(withMilliseconds)
    }

    static func date(from text: String) -> Date? {
        let date = (try? withMilliseconds.parse(text)) ?? (try? wholeSeconds.parse(text))
        return date?.roundedToMilliseconds
    }
}

extension DecodingError {
    /// Путь до сломанного места: `entries.3.kcal`.
    fileprivate var place: String {
        let context: Context
        switch self {
        case .typeMismatch(_, let value), .valueNotFound(_, let value), .keyNotFound(_, let value),
            .dataCorrupted(let value):
            context = value
        @unknown default:
            return "неизвестное место"
        }
        let path = context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }
        return path.isEmpty ? "не удалось прочитать" : path.joined(separator: ".")
    }
}
