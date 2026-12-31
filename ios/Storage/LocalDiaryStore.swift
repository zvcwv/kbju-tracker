import Foundation
import KBJUCore
import SwiftData

/// Дневник в SwiftData. Правила записи живут в `EntryRecord`, тут только чтение и сохранение.
@MainActor
final class LocalDiaryStore: DiaryStore {
    // Не private: бэкап и память о еде лежат в отдельных файлах.
    let context: ModelContext
    let now: () -> Date
    let timeZone: () -> TimeZone

    init(
        container: ModelContainer, now: @escaping () -> Date, timeZone: @escaping () -> TimeZone
    ) {
        context = ModelContext(container)
        // Сохраняем сами: половина изменения не должна попасть на диск.
        context.autosaveEnabled = false
        self.now = now
        self.timeZone = timeZone
    }

    func save(_ draft: EntryDraft) throws {
        let row = try entryRow(draft.id)
        let record = try EntryRecord(
            draft: draft, previous: row?.record(), now: now(), timeZone: timeZone())
        try commit {
            if let row {
                try correctFood(from: try row.record(), to: record)
                row.update(from: record)
            } else {
                context.insert(SchemaV1.Entry(record))
            }
        }
    }

    func delete(_ id: UUID) throws {
        try setDeleted(id, true)
    }

    func restore(_ id: UUID) throws {
        try setDeleted(id, false)
    }

    func day(_ key: DayKey) throws -> DaySummary {
        let text = key.description
        let rows = try context.fetch(
            FetchDescriptor<SchemaV1.Entry>(
                predicate: #Predicate { $0.dayKey == text && $0.deletedAt == nil },
                // Блюда одного «Записать» совпадают по времени до миллисекунды.
                // Без названия их порядок менялся бы от запуска к запуску.
                sortBy: [
                    SortDescriptor(\.eatenAt), SortDescriptor(\.createdAt), SortDescriptor(\.name),
                ]))
        return DaySummary(
            day: key, entries: try rows.map { try $0.record() },
            goal: try goals().target(on: key))
    }

    func hasEntries() throws -> Bool {
        try context.fetchCount(
            FetchDescriptor<SchemaV1.Entry>(predicate: #Predicate { $0.deletedAt == nil })) > 0
    }

    func setGoal(_ target: Nutrition) throws {
        let target = target.roundedToHundredths
        guard GoalRecord.isValid(target) else { throw DiaryError.wrongGoal }
        let today = today()
        let text = today.description
        let row = try context.fetch(
            FetchDescriptor<SchemaV1.Goal>(predicate: #Predicate { $0.validFrom == text })
        ).first
        let record = GoalRecord(
            id: row?.id ?? UUID(), target: target, validFrom: today,
            updatedAt: now().roundedToMilliseconds)
        try commit {
            if let row {
                row.update(from: record)
            } else {
                context.insert(SchemaV1.Goal(record))
            }
        }
    }

    func month(_ key: MonthKey) throws -> MonthSummary {
        // Дни это строки вида 2026-12-31, поэтому сравнение строк совпадает с порядком дней.
        let first = "\(key)-01"
        let last = "\(key)-31"
        let rows = try context.fetch(
            FetchDescriptor<SchemaV1.Entry>(
                predicate: #Predicate {
                    $0.dayKey >= first && $0.dayKey <= last && $0.deletedAt == nil
                }))
        return MonthSummary(
            month: key, entries: try rows.map { try $0.record() }, goals: try goals(),
            today: today())
    }

    func setWeight(_ kg: Decimal, on day: DayKey) throws {
        guard WeightRecord.isValid(kg: kg) else { throw DiaryError.wrongWeight }
        let text = day.description
        let row = try context.fetch(
            FetchDescriptor<SchemaV1.Weight>(predicate: #Predicate { $0.dayKey == text })
        ).first
        let record = WeightRecord(
            id: row?.id ?? UUID(), dayKey: day, kg: kg.roundedToHundredths,
            updatedAt: now().roundedToMilliseconds)
        try commit {
            if let row {
                row.update(from: record)
            } else {
                context.insert(SchemaV1.Weight(record))
            }
        }
    }

    func weights(from: DayKey, to: DayKey) throws -> [WeightRecord] {
        let first = from.description
        let last = to.description
        return try context.fetch(
            FetchDescriptor<SchemaV1.Weight>(
                predicate: #Predicate { $0.dayKey >= first && $0.dayKey <= last },
                sortBy: [SortDescriptor(\.dayKey)])
        ).map { try $0.record() }
    }

    func goalAdvice() throws -> GoalAdvice {
        let today = today()
        return GoalAdvice.make(
            weights: try weights(from: today.adding(days: -13), to: today), today: today,
            goalChangedOn: try goals().map(\.validFrom).max())
    }

    private func goals() throws -> [GoalRecord] {
        try context.fetch(FetchDescriptor<SchemaV1.Goal>()).map { try $0.record() }
    }

    private func today() -> DayKey {
        DayKey(date: now(), timeZone: timeZone())
    }

    private func setDeleted(_ id: UUID, _ isDeleted: Bool) throws {
        guard let row = try entryRow(id) else { throw DiaryError.notFound }
        guard (row.deletedAt != nil) != isDeleted else { return }
        let moment = now().roundedToMilliseconds
        try commit {
            row.deletedAt = isDeleted ? moment : nil
            row.updatedAt = moment
        }
    }

    func entryRow(_ id: UUID) throws -> SchemaV1.Entry? {
        try context.fetch(FetchDescriptor<SchemaV1.Entry>(predicate: #Predicate { $0.id == id }))
            .first
    }

    /// Всё или ничего: сбой сохранения откатывает изменения в памяти.
    func commit(_ changes: () throws -> Void) throws {
        do {
            try changes()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
