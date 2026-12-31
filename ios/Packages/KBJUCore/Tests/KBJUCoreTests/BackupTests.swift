import Foundation
import Testing

@testable import KBJUCore

/// Бэкап, в котором заполнено всё.
func sampleBackup() -> Backup {
    let foodID = UUID()
    let moment = Date(timeIntervalSinceReferenceDate: 820_000_000.123)
    var eaten = entry("2026-12-31", kcal: dec("421.37"), protein: dec("0.1"))
    eaten.nameKo = "신라면"
    eaten.name = "Лапша \"острая\", 1/2"
    eaten.foodID = foodID
    eaten.unit = .ml
    eaten.updatedAt = moment
    var deleted = entry("2026-12-30", kcal: 100)
    deleted.deletedAt = moment
    deleted.source = FoodSource(rawValue: "mfds")

    return Backup(
        exportedAt: moment, appVersion: "0.1.0",
        entries: [eaten, deleted],
        goals: [goal("2026-12-01", kcal: 2600)],
        foods: [
            FoodRecord(
                id: foodID, name: "Лапша", nameKo: "신라면", barcode: "8801043014809", basis: .g,
                per100: Per100(kcal: 421, proteinG: dec("8.3"), carbsG: 66, fatG: dec("13.33")),
                packageAmount: 120, source: .openFoodFacts, sourceRef: nil, updatedAt: moment)
        ],
        aliases: [
            AliasRecord(
                id: UUID(), alias: "лапша", foodID: foodID, defaultGrams: 120,
                recentGrams: [120, dec("60.5")], uses: 2, lastUsedAt: moment, updatedAt: moment)
        ],
        weights: [
            WeightRecord(id: UUID(), dayKey: day("2026-12-31"), kg: dec("71.35"), updatedAt: moment)
        ],
        corrections: [
            CorrectionRecord(
                id: UUID(), analysisID: UUID(), itemIndex: 0, predictedJSON: #"{"grams":100}"#,
                finalJSON: #"{"grams":120}"#, createdAt: moment)
        ])
}

struct BackupCodecTests {
    @Test func roundTripLosesNothing() throws {
        let backup = sampleBackup()

        let data = try BackupCodec.encode(backup)
        let decoded = try BackupCodec.decode(data)

        #expect(decoded == backup)
        #expect(try BackupCodec.encode(decoded) == data)
    }

    /// Миллисекунды и сотые ломаются, если число по дороге проходит через Double.
    @Test func manyValuesSurviveRoundTrip() throws {
        var backup = Backup.empty(exportedAt: date("2026-12-31T00:00:00Z"))
        backup.weights = (0..<2_000).map { index in
            WeightRecord(
                id: UUID(), dayKey: day("2020-01-01").adding(days: index),
                kg: 20 + Decimal(index) / 100,
                updatedAt: Date(timeIntervalSinceReferenceDate: 820_000_000 + Double(index) / 1000)
                    .roundedToMilliseconds)
        }

        #expect(try BackupCodec.decode(BackupCodec.encode(backup)) == backup)
    }

    @Test func fileIsReadableAndHasHeader() throws {
        let text = try #require(
            String(data: try BackupCodec.encode(sampleBackup()), encoding: .utf8))

        #expect(text.contains(#""format" : "kbju-backup""#))
        #expect(text.contains(#""formatVersion" : 1"#))
        #expect(text.contains(#""dayKey" : "2026-12-31""#))
        #expect(text.contains(#""kg" : 71.35"#))
        #expect(text.contains("신라면"))
        #expect(text.contains(#".123Z""#))
    }

    /// Набор полей перечислен явно: новое поле не попадёт в файл незаметно, тем более ключ.
    @Test func fileHasOnlyKnownSections() throws {
        let data = try BackupCodec.encode(sampleBackup())
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(
            Set(json.keys) == [
                "format", "formatVersion", "exportedAt", "appVersion", "entries", "goals",
                "foods", "aliases", "weights", "corrections",
            ])
        let text = String(decoding: data, as: UTF8.self).lowercased()
        #expect(!text.contains("apikey"))
        #expect(!text.contains("gemini"))
    }

    @Test func fileNameHasDay() {
        #expect(BackupCodec.fileName(for: day("2026-12-31")) == "kbju-backup-2026-12-31.json")
    }

    @Test(arguments: ["", "не json", "[]", "{}", #"{"format":"other","formatVersion":1}"#])
    func foreignFileIsRejected(text: String) {
        #expect(throws: BackupError.notBackup) { try BackupCodec.decode(Data(text.utf8)) }
    }

    @Test func newerVersionIsRejected() {
        let text = #"{"format":"kbju-backup","formatVersion":2,"entries":"другой вид"}"#

        #expect(throws: BackupError.newerVersion) { try BackupCodec.decode(Data(text.utf8)) }
        #expect(
            BackupError.newerVersion.errorDescription == "Файл из более новой версии приложения")
    }

    @Test func cutFileIsRejected() throws {
        let data = try BackupCodec.encode(sampleBackup())

        #expect(throws: BackupError.self) { try BackupCodec.decode(data.prefix(data.count / 2)) }
    }

    @Test(arguments: [
        (#""dayKey" : "2026-12-31""#, #""dayKey" : "2026-12-32""#),
        (#""meal" : "lunch""#, #""meal" : "brunch""#),
        (#""kg" : 71.35"#, #""kg" : "много""#),
        (#""kg" : 71.35"#, #""kg" : 7"#),
        (#""grams" : 100"#, #""grams" : 0"#),
        (#""kcal" : 421.37"#, #""kcal" : -421.37"#),
        (#""kcal" : 2600"#, #""kcal" : 0"#),
        (#""defaultGrams" : 120"#, #""defaultGrams" : -1"#),
        (#""alias" : "лапша""#, #""alias" : """#),
    ])
    func damagedValueIsRejected(original: String, broken: String) throws {
        let text = String(decoding: try BackupCodec.encode(sampleBackup()), as: UTF8.self)
        let damaged = text.replacingOccurrences(of: original, with: broken)
        try #require(damaged != text)

        #expect {
            try BackupCodec.decode(Data(damaged.utf8))
        } throws: { error in
            guard case BackupError.damaged = error else { return false }
            return (error as? BackupError)?.errorDescription?.isEmpty == false
        }
    }

    @Test func duplicatesAreRejected() throws {
        var twoEntries = sampleBackup()
        twoEntries.entries.append(twoEntries.entries[0])
        var twoWeights = sampleBackup()
        var sameDay = twoWeights.weights[0]
        sameDay.id = UUID()
        twoWeights.weights.append(sameDay)

        #expect(throws: BackupError.self) { try BackupCodec.decode(BackupCodec.encode(twoEntries)) }
        #expect(throws: BackupError.self) { try BackupCodec.decode(BackupCodec.encode(twoWeights)) }
    }

    @Test func aliasNeedsItsFood() throws {
        var backup = sampleBackup()
        backup.foods = []

        #expect(throws: BackupError.self) { try BackupCodec.decode(BackupCodec.encode(backup)) }
    }

    @Test func dateWithOffsetAndWithoutMillisecondsIsRead() throws {
        let text = String(decoding: try BackupCodec.encode(sampleBackup()), as: UTF8.self)
        let pattern = try Regex(#""exportedAt" : "[^"]+""#)
        let edited = text.replacing(pattern, with: #""exportedAt" : "2026-12-31T09:00:00+09:00""#)

        #expect(
            try BackupCodec.decode(Data(edited.utf8)).exportedAt == date("2026-12-31T00:00:00Z"))
    }
}

struct BackupMergeTests {
    private let old = date("2026-12-01T00:00:00Z")
    private let new = date("2026-12-02T00:00:00Z")

    @Test func importIntoEmptyAddsEverything() {
        let backup = sampleBackup()

        let plan = BackupMerge(current: .empty(exportedAt: old), incoming: backup)

        #expect(plan.entries.added == backup.entries)
        #expect(plan.added == 7)
        #expect(plan.updated == 0)
        #expect(plan.unchanged == 0)
        #expect(!plan.isEmpty)
    }

    @Test func sameFileAgainChangesNothing() {
        let backup = sampleBackup()

        let plan = BackupMerge(current: backup, incoming: backup)

        #expect(plan.isEmpty)
        #expect(plan.unchanged == 7)
    }

    @Test func laterEditWins() {
        var local = Backup.empty(exportedAt: old)
        var file = Backup.empty(exportedAt: old)
        var newerInFile = entry("2026-12-01", kcal: 100)
        var newerLocally = entry("2026-12-01", kcal: 200)
        newerInFile.updatedAt = old
        newerLocally.updatedAt = new
        local.entries = [newerInFile, newerLocally]
        newerInFile.updatedAt = new
        newerInFile.name = "Из файла"
        newerLocally.updatedAt = old
        newerLocally.name = "Старое"
        file.entries = [newerInFile, newerLocally]

        let plan = BackupMerge(current: local, incoming: file)

        #expect(plan.entries.updated == [newerInFile])
        #expect(plan.entries.unchanged == 1)
    }

    @Test func laterDeletionWins() {
        var local = Backup.empty(exportedAt: old)
        var record = entry("2026-12-01", kcal: 100)
        record.updatedAt = old
        local.entries = [record]
        record.updatedAt = new
        record.deletedAt = new
        var file = Backup.empty(exportedAt: old)
        file.entries = [record]

        #expect(BackupMerge(current: local, incoming: file).entries.updated == [record])
    }

    /// На двух телефонах у одного дня разные id. Ключ тут день, а не id.
    @Test func goalsWeightsAndAliasesMatchByMeaning() {
        var file = sampleBackup()
        file.entries = []
        file.corrections = []
        var local = file
        file.goals[0].id = UUID()
        file.goals[0].updatedAt = file.goals[0].updatedAt.addingTimeInterval(1)
        file.weights[0].id = UUID()
        file.weights[0].updatedAt = file.weights[0].updatedAt.addingTimeInterval(1)
        local.aliases[0].id = UUID()
        local.aliases[0].updatedAt = local.aliases[0].updatedAt.addingTimeInterval(1)

        let plan = BackupMerge(current: local, incoming: file)

        #expect(plan.added == 0)
        #expect(plan.goals.updated == file.goals)
        #expect(plan.weights.updated == file.weights)
        #expect(plan.aliases.unchanged == 1)
        #expect(plan.foods.unchanged == 1)
    }
}

struct BackupPreviewTests {
    @Test func previewCountsEverySection() {
        let backup = sampleBackup()
        var current = Backup.empty(exportedAt: backup.exportedAt)
        current.entries = [backup.entries[0]]
        current.entries[0].updatedAt -= 10

        let sections = BackupMerge(current: current, incoming: backup).sections

        #expect(sections.first?.title == "Записи")
        #expect(sections.first?.text == "добавится 1, обновится 1")
        #expect(sections.count == 6)
        #expect(
            BackupMerge(current: backup, incoming: backup).sections.first?.text == "без изменений 2"
        )
        #expect(BackupMerge(current: backup, incoming: current).sections.count == 1)
    }
}
