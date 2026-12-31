import Foundation

/// Содержимое файла бэкапа. Ключа Gemini, фото и журнала запросов тут нет намеренно.
public struct Backup: Codable, Sendable, Equatable {
    public static let formatName = "kbju-backup"
    public static let currentVersion = 1

    public var format = Backup.formatName
    public var formatVersion = Backup.currentVersion
    public var exportedAt: Date
    public var appVersion: String
    /// Вместе с удалёнными: иначе импорт на другом телефоне вернул бы их.
    public var entries: [EntryRecord]
    public var goals: [GoalRecord]
    public var foods: [FoodRecord]
    public var aliases: [AliasRecord]
    public var weights: [WeightRecord]
    public var corrections: [CorrectionRecord]

    public init(
        exportedAt: Date, appVersion: String, entries: [EntryRecord], goals: [GoalRecord],
        foods: [FoodRecord], aliases: [AliasRecord], weights: [WeightRecord],
        corrections: [CorrectionRecord]
    ) {
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.entries = entries
        self.goals = goals
        self.foods = foods
        self.aliases = aliases
        self.weights = weights
        self.corrections = corrections
    }

    static func empty(exportedAt: Date) -> Backup {
        Backup(
            exportedAt: exportedAt, appVersion: "", entries: [], goals: [], foods: [],
            aliases: [], weights: [], corrections: [])
    }
}

public enum BackupError: Error, Equatable, LocalizedError {
    case notBackup
    case newerVersion
    /// В скобках место в файле, чтобы его можно было найти.
    case damaged(String)

    public var errorDescription: String? {
        switch self {
        case .notBackup: "Это не бэкап КБЖУ"
        case .newerVersion: "Файл из более новой версии приложения"
        case .damaged(let place): "Файл повреждён: \(place). Дневник не изменился."
        }
    }
}
