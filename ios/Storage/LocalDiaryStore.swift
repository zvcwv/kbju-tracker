import Foundation
import KBJUCore
import SwiftData

/// Дневник в SwiftData. Правила записи живут в `EntryRecord`, тут только чтение и сохранение.
@MainActor
final class LocalDiaryStore: DiaryStore {
    private let context: ModelContext
    private let now: () -> Date
    private let timeZone: () -> TimeZone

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
                sortBy: [SortDescriptor(\.eatenAt), SortDescriptor(\.createdAt)]))
        return DaySummary(
            day: key, entries: try rows.map { try $0.record() },
            goal: try goals().target(on: key))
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

    private func entryRow(_ id: UUID) throws -> SchemaV1.Entry? {
        try context.fetch(FetchDescriptor<SchemaV1.Entry>(predicate: #Predicate { $0.id == id }))
            .first
    }

    /// Всё или ничего: сбой сохранения откатывает изменения в памяти.
    private func commit(_ changes: () throws -> Void) throws {
        do {
            try changes()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
