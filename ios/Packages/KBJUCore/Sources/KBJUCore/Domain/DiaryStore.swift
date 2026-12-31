import Foundation

/// Единственный вход в дневник. Экраны не знают, где лежат данные.
@MainActor
public protocol DiaryStore {
    /// Создаёт запись или правит существующую с тем же `id`.
    func save(_ draft: EntryDraft) throws
    /// Мягкое удаление: запись остаётся в базе, её можно вернуть.
    func delete(_ id: UUID) throws
    func restore(_ id: UUID) throws
    func day(_ key: DayKey) throws -> DaySummary
    /// Новая цель действует с сегодняшнего дня. Прошлые дни держат старую.
    func setGoal(_ target: Nutrition) throws
}
