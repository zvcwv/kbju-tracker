import Foundation

/// План импорта: что добавить и что заменить. Базу не трогает, поэтому годится и для
/// предпросмотра, и для самого импорта.
public struct BackupMerge: Sendable, Equatable {
    public struct Changes<Record: Sendable & Equatable>: Sendable, Equatable {
        public var added: [Record] = []
        public var updated: [Record] = []
        public var unchanged = 0
    }

    public let entries: Changes<EntryRecord>
    public let goals: Changes<GoalRecord>
    public let foods: Changes<FoodRecord>
    public let aliases: Changes<AliasRecord>
    public let weights: Changes<WeightRecord>
    public let corrections: Changes<CorrectionRecord>

    public init(current: Backup, incoming: Backup) {
        entries = Self.merge(current.entries, incoming.entries, key: \.id, version: \.updatedAt)
        foods = Self.merge(current.foods, incoming.foods, key: \.id, version: \.updatedAt)
        // У этих на двух телефонах разные id, поэтому сравниваем по смыслу.
        goals = Self.merge(current.goals, incoming.goals, key: \.validFrom, version: \.updatedAt)
        weights = Self.merge(current.weights, incoming.weights, key: \.dayKey, version: \.updatedAt)
        aliases = Self.merge(current.aliases, incoming.aliases, key: \.alias, version: \.updatedAt)
        // Исправления не меняются, время создания у одинаковых id совпадает.
        corrections = Self.merge(
            current.corrections, incoming.corrections, key: \.id, version: \.createdAt)
    }

    public var added: Int {
        entries.added.count + goals.added.count + foods.added.count + aliases.added.count
            + weights.added.count + corrections.added.count
    }

    public var updated: Int {
        entries.updated.count + goals.updated.count + foods.updated.count
            + aliases.updated.count + weights.updated.count + corrections.updated.count
    }

    public var unchanged: Int {
        entries.unchanged + goals.unchanged + foods.unchanged + aliases.unchanged
            + weights.unchanged + corrections.unchanged
    }

    /// Строки предпросмотра. Пустых разделов нет.
    public struct Section: Sendable, Equatable, Identifiable {
        public let title: String
        public let added: Int
        public let updated: Int
        public let unchanged: Int

        public var id: String { title }

        public var text: String {
            [("добавится", added), ("обновится", updated), ("без изменений", unchanged)]
                .filter { $0.1 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: ", ")
        }
    }

    public var sections: [Section] {
        func section<Record>(_ title: String, _ changes: Changes<Record>) -> Section {
            Section(
                title: title, added: changes.added.count, updated: changes.updated.count,
                unchanged: changes.unchanged)
        }
        return [
            section("Записи", entries), section("Цели", goals), section("Продукты", foods),
            section("Названия блюд", aliases), section("Вес", weights),
            section("Исправления", corrections),
        ].filter { !$0.text.isEmpty }
    }

    public var isEmpty: Bool { added == 0 && updated == 0 }

    /// Побеждает более поздняя правка. При равном времени остаётся то, что уже на телефоне.
    private static func merge<Record, Key: Hashable>(
        _ current: [Record], _ incoming: [Record], key: (Record) -> Key, version: (Record) -> Date
    ) -> Changes<Record> {
        let versions = Dictionary(
            current.map { (key($0), version($0)) }, uniquingKeysWith: { max($0, $1) })
        var changes = Changes<Record>()
        for record in incoming {
            guard let existing = versions[key(record)] else {
                changes.added.append(record)
                continue
            }
            if version(record) > existing {
                changes.updated.append(record)
            } else {
                changes.unchanged += 1
            }
        }
        return changes
    }
}
