import Foundation

/// Дневник таблицей: для Excel, Numbers и Google Таблиц. Обратно не импортируется.
public enum DiaryCSV {
    public static func make(entries: [EntryRecord], timeZone: TimeZone) -> String {
        let header = [
            "Дата", "Время", "Приём пищи", "Название", "Количество", "Единица", "Ккал", "Белки",
            "Жиры",
            "Углеводы", "Источник",
        ]
        let rows =
            entries
            .filter { $0.deletedAt == nil }
            .sorted { ($0.dayKey, $0.eatenAt) < ($1.dayKey, $1.eatenAt) }
            .map { entry in
                [
                    entry.dayKey.description,
                    ClockTime(date: entry.eatenAt, timeZone: timeZone).description,
                    entry.meal.title,
                    entry.name, "\(entry.grams)", entry.unit.title, "\(entry.total.kcal)",
                    "\(entry.total.proteinG)", "\(entry.total.fatG)", "\(entry.total.carbsG)",
                    entry.source.title,
                ]
            }
        let lines = ([header] + rows).map { $0.map(escaped).joined(separator: ",") }
        // Без метки BOM в начале Excel показывает кириллицу кракозябрами.
        return "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
    }

    private static func escaped(_ text: String) -> String {
        guard text.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
