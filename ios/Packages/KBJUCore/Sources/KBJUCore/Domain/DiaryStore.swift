import Foundation

/// Единственный вход в дневник. Экраны не знают, где лежат данные.
@MainActor
public protocol DiaryStore {
    /// Создаёт запись или правит существующую с тем же `id`.
    func save(_ draft: EntryDraft) throws
    /// «Записать» на экране подтверждения: записи, память о блюдах и исправления одной
    /// операцией. Уже записанное блюдо второй раз не пишется.
    /// `pending`: снимок из очереди, с которого эта еда. Он уходит из очереди той же операцией:
    /// иначе сбой между ними предложил бы записать еду ещё раз.
    func confirm(_ foods: [ConfirmedFood], pending: UUID?) throws
    /// Мягкое удаление: запись остаётся в базе, её можно вернуть.
    func delete(_ id: UUID) throws
    func restore(_ id: UUID) throws
    func day(_ key: DayKey) throws -> DaySummary
    /// Пуст ли дневник. Удалённые не считаются.
    func hasEntries() throws -> Bool
    /// Новая цель действует с сегодняшнего дня. Прошлые дни держат старую.
    func setGoal(_ target: Nutrition) throws
    func month(_ key: MonthKey) throws -> MonthSummary
    /// Вес за день. Второе значение за тот же день заменяет первое.
    func setWeight(_ kg: Decimal, on day: DayKey) throws
    /// Взвешивания по порядку дней, границы входят.
    func weights(from: DayKey, to: DayKey) throws -> [WeightRecord]
    func goalAdvice() throws -> GoalAdvice
    func makeBackup(appVersion: String) throws -> Backup
    /// Что изменит импорт. Дневник не меняется.
    func previewImport(_ backup: Backup) throws -> BackupMerge
    @discardableResult
    func importBackup(_ backup: Backup) throws -> BackupMerge
    /// Весь дневник таблицей, без удалённых записей.
    func exportCSV() throws -> String
}

extension DiaryStore {
    /// Еда не из очереди.
    public func confirm(_ foods: [ConfirmedFood]) throws {
        try confirm(foods, pending: nil)
    }
}
