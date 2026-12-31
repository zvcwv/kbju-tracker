import Foundation

/// Строка о последнем экспорте. Дневник лежит на одном телефоне, другой копии нет.
public struct BackupReminder: Sendable, Equatable {
    public static let maxDays = 7

    public let text: String
    public let isNeeded: Bool

    public init(lastExport: Date?, hasEntries: Bool, now: Date, timeZone: TimeZone) {
        guard let lastExport else {
            text = "Экспорта ещё не было"
            isNeeded = hasEntries
            return
        }
        // Часы могли перевести назад, поэтому не меньше нуля.
        let days = max(
            0,
            DayKey(date: lastExport, timeZone: timeZone)
                .days(until: DayKey(date: now, timeZone: timeZone)))
        isNeeded = days > Self.maxDays
        switch days {
        case 0: text = "Последний экспорт сегодня"
        case 1: text = "Последний экспорт вчера"
        default:
            text = "Последний экспорт \(days) " + plural(days, "день", "дня", "дней") + " назад"
        }
    }
}
