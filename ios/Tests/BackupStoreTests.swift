import Foundation
import KBJUCore
import SwiftData
import Testing

@testable import KBJU

@MainActor
struct BackupStoreTests {
    private let clock = TestClock()
    private let today = dayKey("2026-12-31")

    @Test func emptyAppIsRestoredFromFile() throws {
        let source = try makeStore(clock)
        let deleted = riceDraft()
        try source.save(riceDraft(grams: Decimal(string: "33.33") ?? 0))
        try source.save(deleted)
        try source.delete(deleted.id)
        try source.setGoal(Nutrition(kcal: 2800, proteinG: 130, carbsG: 400, fatG: 80))
        try source.setWeight(Decimal(string: "71.35") ?? 0, on: today)
        // Продукты, названия и исправления экраны пока не создают: кладём их через импорт.
        try source.importBackup(memoryBackup())
        let file = try BackupCodec.encode(source.makeBackup(appVersion: "0.1.0"))

        let target = try makeStore(clock)
        let plan = try target.importBackup(BackupCodec.decode(file))

        #expect(plan.added == 7)
        #expect(try BackupCodec.encode(target.makeBackup(appVersion: "0.1.0")) == file)
        #expect(try target.day(today) == source.day(today))
        #expect(try target.day(today).entries.count == 1)
    }

    @Test func secondImportChangesNothing() throws {
        let store = try makeStore(clock)
        try store.save(riceDraft())
        try store.importBackup(memoryBackup())
        let backup = try store.makeBackup(appVersion: "0.1.0")

        #expect(try store.importBackup(backup).isEmpty)
        #expect(try store.makeBackup(appVersion: "0.1.0") == backup)
    }

    @Test func laterEditWins() throws {
        let store = try makeStore(clock)
        let edited = riceDraft(grams: 100)
        var stale = riceDraft(grams: 100)
        try store.save(edited)
        try store.save(stale)
        try store.setWeight(70, on: today)
        var backup = try store.makeBackup(appVersion: "0.1.0")

        // В файле правка записи и веса позже, а вторую запись позже поправили на телефоне.
        let later = clock.now.addingTimeInterval(60)
        for index in backup.entries.indices where backup.entries[index].id == edited.id {
            backup.entries[index].grams = 300
            backup.entries[index].updatedAt = later
        }
        backup.weights[0].kg = 72
        backup.weights[0].id = UUID()
        backup.weights[0].updatedAt = later
        clock.now = later
        stale.grams = 50
        try store.save(stale)

        let preview = try store.previewImport(backup)
        #expect(preview.updated == 2)
        #expect(preview.unchanged == 1)
        #expect(try store.day(today).entries.contains { $0.grams == 300 } == false)

        try store.importBackup(backup)

        let grams = Dictionary(
            uniqueKeysWithValues: try store.day(today).entries.map { ($0.id, $0.grams) })
        #expect(grams == [edited.id: 300, stale.id: 50])
        #expect(try store.weights(from: today, to: today).map(\.kg) == [72])
    }

    @Test func memoryIsUpdatedToo() throws {
        let store = try makeStore(clock)
        var backup = memoryBackup()
        try store.importBackup(backup)
        backup.foods[0].name = "Другое"
        backup.foods[0].updatedAt += 60
        backup.aliases[0].uses = 9
        backup.aliases[0].updatedAt += 60

        #expect(try store.importBackup(backup).updated == 2)

        let result = try store.makeBackup(appVersion: "0.1.0")
        #expect(result.foods == backup.foods)
        #expect(result.aliases == backup.aliases)
    }

    /// Диск не принял изменения: в памяти тоже не должно остаться половины импорта.
    @Test func failedImportIsRolledBack() throws {
        let url = try temporaryDatabaseURL()
        let draft = riceDraft()
        try makeStore(clock, container: DiaryDatabase.open(at: url)).save(draft)

        let readOnly = try ModelContainer(
            for: Schema(versionedSchema: SchemaV1.self),
            configurations: ModelConfiguration(url: url, allowsSave: false))
        let store = try makeStore(clock, container: readOnly)
        var backup = memoryBackup()
        var entry = try #require(try store.day(today).entries.first)
        entry.grams = 999
        entry.updatedAt += 60
        backup.entries = [entry]

        #expect(throws: (any Error).self) { try store.importBackup(backup) }

        let after = try store.makeBackup(appVersion: "0.1.0")
        #expect(after.entries.map(\.grams) == [200])
        #expect(after.foods.isEmpty)
    }

    @Test func csvHasLiveEntriesOnly() throws {
        let store = try makeStore(clock)
        let deleted = riceDraft(grams: 777)
        try store.save(riceDraft())
        try store.save(deleted)
        try store.delete(deleted.id)

        let csv = try store.exportCSV()

        #expect(csv.contains("2026-12-31,12:30,Обед,Рис,200,г,260,6,2,56,С этикетки"))
        #expect(!csv.contains("777"))
    }

    private func memoryBackup() -> Backup {
        let foodID = UUID()
        return Backup(
            exportedAt: clock.now, appVersion: "0.1.0", entries: [], goals: [],
            foods: [
                FoodRecord(
                    id: foodID, name: "Лапша", nameKo: "신라면", barcode: "8801043014809",
                    basis: .g, per100: Per100(kcal: 421, proteinG: 8, carbsG: 66, fatG: 13),
                    packageAmount: 120, source: .openFoodFacts, sourceRef: "off",
                    updatedAt: clock.now)
            ],
            aliases: [
                AliasRecord(
                    id: UUID(), alias: "лапша", foodID: foodID, defaultGrams: 120,
                    recentGrams: [120, 60], uses: 2, lastUsedAt: clock.now, updatedAt: clock.now)
            ],
            weights: [],
            corrections: [
                CorrectionRecord(
                    id: UUID(), analysisID: UUID(), itemIndex: 0, predictedJSON: "{}",
                    finalJSON: "{}", createdAt: clock.now)
            ])
    }

    @Test func tableIsMadeFromTheDiary() throws {
        let dependencies = try Demo.day.dependencies()
        let table = BackupStore(dependencies).table

        #expect(table.name == "kbju-2026-12-31.csv")
        #expect(try table.make() == dependencies.diary.exportCSV())
        #expect(try table.make().contains("Шин рамён"))
    }
}
