import Foundation
import SwiftData
import Testing

@testable import KBJU

@MainActor
struct DiaryDatabaseTests {
    @Test func dataSurvivesReopening() throws {
        let url = try temporaryDatabaseURL()

        do {
            let context = ModelContext(try DiaryDatabase.open(at: url))
            context.insert(weight(day: "2026-12-31", kg: "71.35"))
            try context.save()
        }

        let context = ModelContext(try DiaryDatabase.open(at: url))
        let weights = try context.fetch(FetchDescriptor<SchemaV1.Weight>())
        #expect(weights.map(\.dayKey) == ["2026-12-31"])
        #expect(weights.map(\.kg) == [Decimal(string: "71.35")])
    }

    /// SQLite хранит дробные числа как двоичные. Проверяем, что сотые возвращаются без хвоста.
    @Test func hundredthsAreStoredExactly() throws {
        let url = try temporaryDatabaseURL()
        let samples = stride(from: 1, to: 900_000, by: 1_777).map { Decimal($0) / 100 }

        do {
            let context = ModelContext(try DiaryDatabase.open(at: url))
            for (index, value) in samples.enumerated() {
                let row = weight(day: String(index), kg: "0")
                row.kg = value
                context.insert(row)
            }
            try context.save()
        }

        let context = ModelContext(try DiaryDatabase.open(at: url))
        let rows = try context.fetch(FetchDescriptor<SchemaV1.Weight>())
        let stored = Dictionary(uniqueKeysWithValues: rows.map { ($0.dayKey, $0.kg) })
        #expect(stored.count == samples.count)
        for (index, value) in samples.enumerated() {
            #expect(stored[String(index)] == value)
        }
    }

    /// Обновление поверх старой версии. Файл записан приложением с `SchemaV1` и лежит в git,
    /// поэтому тест заметит и случайную правку старой схемы, и забытую миграцию.
    @Test func databaseFromVersionOneKeepsItsData() throws {
        let fixture = try #require(
            Bundle(for: TestClock.self).url(forResource: "diary-v1", withExtension: "store"))
        let url = try temporaryDatabaseURL()
        try FileManager.default.copyItem(at: fixture, to: url)

        let store = try makeStore(TestClock(), container: DiaryDatabase.open(at: url))

        let today = try store.day(dayKey("2026-12-31"))
        #expect(today.entries.map(\.name) == ["Рис"])
        #expect(today.total.kcal == 260)
        #expect(today.goal.kcal == 2700)
        let yesterday = try store.day(dayKey("2026-12-30"))
        #expect(yesterday.entries.map(\.grams) == [Decimal(string: "120.55")])
        #expect(
            try store.weights(from: dayKey("2026-12-01"), to: dayKey("2026-12-31")).map(\.kg)
                == [Decimal(string: "71.35")])
        #expect(try store.recentFoods(limit: 5).map(\.name) == ["Рис"])
        #expect(try store.pendingPhotos().map(\.scaleGrams) == [412])
        // Удалённая запись тоже цела: она нужна бэкапу.
        #expect(try store.makeBackup(appVersion: "1").entries.count == 3)
    }

    /// Файл не открылся: ошибка есть, а сам файл не тронут.
    @Test func brokenFileIsNotDeleted() throws {
        let url = try temporaryDatabaseURL()
        let garbage = Data("это не база".utf8)
        try garbage.write(to: url)

        #expect(throws: (any Error).self) { try DiaryDatabase.open(at: url) }
        #expect(try Data(contentsOf: url) == garbage)
    }

    private func weight(day: String, kg: String) -> SchemaV1.Weight {
        SchemaV1.Weight(
            id: UUID(), dayKey: day, kg: Decimal(string: kg) ?? 0,
            updatedAt: Date(timeIntervalSince1970: 0))
    }
}

/// Каждому тесту своя папка, чтобы параллельные тесты не делили файл.
func temporaryDatabaseURL() throws -> URL {
    let folder = FileManager.default.temporaryDirectory
        .appending(path: "kbju-tests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder.appending(path: "diary.store")
}
