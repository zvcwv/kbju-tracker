import Foundation
import KBJUCore
import SwiftData

extension LocalDiaryStore {
    /// Порядок строк постоянный: два экспорта одних данных дают одинаковые файлы.
    func makeBackup(appVersion: String) throws -> Backup {
        Backup(
            exportedAt: now().roundedToMilliseconds, appVersion: appVersion,
            entries: try rows(SchemaV1.Entry.self).map { try $0.record() }
                .sorted { ($0.eatenAt, $0.id.uuidString) < ($1.eatenAt, $1.id.uuidString) },
            goals: try rows(SchemaV1.Goal.self).map { try $0.record() }
                .sorted { $0.validFrom < $1.validFrom },
            foods: try rows(SchemaV1.Food.self).map { try $0.record() }
                .sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) },
            aliases: try rows(SchemaV1.FoodAlias.self).map { $0.record() }
                .sorted { $0.alias < $1.alias },
            weights: try rows(SchemaV1.Weight.self).map { try $0.record() }
                .sorted { $0.dayKey < $1.dayKey },
            corrections: try rows(SchemaV1.Correction.self).map { $0.record() }
                .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) })
    }

    func previewImport(_ backup: Backup) throws -> BackupMerge {
        // Версия приложения в сравнении не участвует.
        BackupMerge(current: try makeBackup(appVersion: ""), incoming: backup)
    }

    /// План считается заново: после предпросмотра дневник мог измениться.
    @discardableResult
    func importBackup(_ backup: Backup) throws -> BackupMerge {
        let plan = try previewImport(backup)
        try commit {
            for record in plan.entries.added { context.insert(SchemaV1.Entry(record)) }
            for record in plan.goals.added { context.insert(SchemaV1.Goal(record)) }
            for record in plan.foods.added { context.insert(SchemaV1.Food(record)) }
            for record in plan.aliases.added { context.insert(SchemaV1.FoodAlias(record)) }
            for record in plan.weights.added { context.insert(SchemaV1.Weight(record)) }
            for record in plan.corrections.added { context.insert(SchemaV1.Correction(record)) }

            try update(SchemaV1.Entry.self, \.id, plan.entries.updated, \.id) {
                $0.update(from: $1)
            }
            try update(SchemaV1.Goal.self, \.validFrom, plan.goals.updated, \.validFrom.description)
            { $0.update(from: $1) }
            try update(SchemaV1.Food.self, \.id, plan.foods.updated, \.id) { $0.update(from: $1) }
            try update(SchemaV1.FoodAlias.self, \.alias, plan.aliases.updated, \.alias) {
                $0.update(from: $1)
            }
            try update(SchemaV1.Weight.self, \.dayKey, plan.weights.updated, \.dayKey.description) {
                $0.update(from: $1)
            }
            try update(SchemaV1.Correction.self, \.id, plan.corrections.updated, \.id) {
                $0.update(from: $1)
            }
        }
        return plan
    }

    func exportCSV() throws -> String {
        DiaryCSV.make(
            entries: try rows(SchemaV1.Entry.self).map { try $0.record() }, timeZone: timeZone())
    }

    private func rows<Row: PersistentModel>(_ type: Row.Type) throws -> [Row] {
        try context.fetch(FetchDescriptor<Row>())
    }

    private func update<Row: PersistentModel, Record, Key: Hashable>(
        _ type: Row.Type, _ rowKey: (Row) -> Key, _ records: [Record],
        _ recordKey: (Record) -> Key, _ apply: (Row, Record) -> Void
    ) throws {
        guard !records.isEmpty else { return }
        let rowsByKey = Dictionary(
            try rows(type).map { (rowKey($0), $0) }, uniquingKeysWith: { first, _ in first })
        for record in records {
            if let row = rowsByKey[recordKey(record)] { apply(row, record) }
        }
    }
}
