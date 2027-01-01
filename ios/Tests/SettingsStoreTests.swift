import Foundation
import KBJUCore
import Testing

@testable import KBJU

@MainActor
struct GoalStoreTests {
    @Test func savedGoalIsShownAgain() throws {
        let dependencies = try Demo.empty.dependencies()
        let store = GoalStore(diary: dependencies.diary, today: { dependencies.today })
        store.load()
        #expect(store.kcal == "2600")

        store.kcal = "2 750"
        store.protein = "130,5"
        #expect(store.save())

        let goal = try dependencies.diary.day(dependencies.today).goal
        #expect(goal.kcal == 2750)
        #expect(goal.proteinG == Decimal(string: "130.5"))
        #expect(goal.fatG == 70)
    }

    /// Подсказка по весу только заполняет поле, цель меняет сам пользователь.
    @Test func suggestedGoalWaitsForSaving() throws {
        let dependencies = try Demo.empty.dependencies()
        let store = GoalStore(
            diary: dependencies.diary, today: { dependencies.today }, suggestedKcal: 2750)
        store.load()

        #expect(store.kcal == "2750")
        #expect(store.protein == "120")
        #expect(try dependencies.diary.day(dependencies.today).goal.kcal == 2600)
        #expect(store.save())
        #expect(try dependencies.diary.day(dependencies.today).goal.kcal == 2750)
    }

    @Test(arguments: ["", "много", "0", "30002600"])
    func wrongGoalIsNotSaved(kcal: String) throws {
        let dependencies = try Demo.empty.dependencies()
        let store = GoalStore(diary: dependencies.diary, today: { dependencies.today })
        store.load()

        store.kcal = kcal

        #expect(!store.save())
        #expect(store.error != nil)
        #expect(store.kcal == kcal)
        #expect(try dependencies.diary.day(dependencies.today).goal == GoalRecord.defaultTarget)
    }
}

@MainActor
struct GeminiStoreTests {
    @Test func goodKeyIsSavedAndHidden() async throws {
        let dependencies = try Demo.empty.dependencies()
        let store = GeminiStore(dependencies)
        store.load()
        #expect(store.savedKey == nil)

        store.input = "  test-key-1234\n"
        await store.saveKey()

        #expect(store.check == .passed)
        #expect(store.savedKey == "••••1234")
        #expect(store.input.isEmpty)
        #expect(try dependencies.secrets.read(.geminiKey) == "test-key-1234")
    }

    /// Новый ключ может заработать через минуту, поэтому не выбрасываем его.
    @Test func rejectedKeyStays() async throws {
        let store = GeminiStore(try Demo.empty.dependencies())

        store.input = "bad-key-1234"
        await store.saveKey()

        #expect(
            store.check == .failed("Ключ не подошёл. Новый ключ может заработать через минуту."))
        #expect(store.savedKey == "••••1234")
    }

    @Test func textThatIsNotKeyIsKeptInField() async throws {
        let dependencies = try Demo.empty.dependencies()
        let store = GeminiStore(dependencies)

        store.input = "мой ключ"
        await store.saveKey()

        #expect(store.error != nil)
        #expect(store.input == "мой ключ")
        #expect(try dependencies.secrets.read(.geminiKey) == nil)
    }

    @Test func deletedKeyIsGone() async throws {
        let dependencies = try Demo.empty.dependencies()
        let store = GeminiStore(dependencies)
        store.input = "test-key-1234"
        await store.saveKey()

        store.deleteKey()

        #expect(store.savedKey == nil)
        #expect(store.check == .none)
        #expect(try dependencies.secrets.read(.geminiKey) == nil)
    }

    @Test func modelIsRemembered() async throws {
        let dependencies = try Demo.empty.dependencies()
        let store = GeminiStore(dependencies)
        store.input = "test-key-1234"
        await store.saveKey()

        store.model = .flash38

        // Проверка была для старой модели.
        #expect(store.check == .none)
        #expect(GeminiStore(dependencies).model == .flash38)
    }

    @Test func requestsAndResetTimeAreShown() throws {
        let dependencies = try Demo.empty.dependencies()
        try dependencies.journal.add(
            AnalysisRecord(
                id: UUID(), kind: .text, model: "m", promptVersion: "1", status: "ok",
                inputTokens: nil, outputTokens: nil, latencyMs: 1, createdAt: dependencies.now()))
        let store = GeminiStore(dependencies)

        store.load()

        #expect(store.requestsToday == 1)
        #expect(store.resetText == "Обновится завтра в 17:00")
    }
}

@MainActor
struct BackupSettingsTests {
    private func temporaryFile(_ data: Data) throws -> URL {
        let url = try temporaryDatabaseURL().deletingLastPathComponent()
            .appending(path: "backup.json")
        try data.write(to: url)
        return url
    }

    @Test func exportThenImportIntoEmptyApp() async throws {
        let full = try Demo.day.dependencies()
        let source = BackupStore(full)
        source.load()
        #expect(source.reminder?.isNeeded == true)
        source.makeFile()
        let file = try temporaryFile(try #require(source.exported).data)
        source.finishExport(.success(file))
        #expect(source.reminder?.text == "Последний экспорт сегодня")

        let empty = try Demo.empty.dependencies()
        let target = BackupStore(empty)
        await target.open(.success(file))
        #expect(target.preview?.madeOn == "31 декабря 2026")
        #expect(target.preview?.changes.entries.added.count == 5)
        // До подтверждения дневник не меняется.
        #expect(try !empty.diary.hasEntries())

        target.confirmImport()

        #expect(target.preview == nil)
        #expect(try empty.diary.day(empty.today) == full.diary.day(full.today))
    }

    @Test func cancelledExportIsNotCounted() throws {
        let dependencies = try Demo.day.dependencies()
        let store = BackupStore(dependencies)
        store.makeFile()

        store.finishExport(.failure(CocoaError(.fileWriteNoPermission)))

        #expect(dependencies.settings.lastExport == nil)
        #expect(store.error != nil)
    }

    @Test func foreignFileIsRejected() async throws {
        let dependencies = try Demo.day.dependencies()
        let store = BackupStore(dependencies)

        await store.open(.success(try temporaryFile(Data("{}".utf8))))

        #expect(store.error == "Это не бэкап КБЖУ")
        #expect(store.preview == nil)
    }
}

@MainActor
struct LaunchTests {
    /// Настоящая сборка создаёт папку и файл, а второй запуск видит те же записи.
    @Test func liveDiarySurvivesRestart() throws {
        let url = try temporaryDatabaseURL().deletingLastPathComponent()
            .appending(path: "new folder/diary.store")
        let draft = riceDraft()

        try Dependencies.live(databaseURL: url).diary.save(draft)

        let day = try Dependencies.live(databaseURL: url).diary.day(dayKey("2026-12-31"))
        #expect(day.entries.map(\.id) == [draft.id])
        #expect(Launch.databaseFiles(at: url).contains(url))
    }

    @Test func demoIsChosenByArgument() {
        #expect(Demo(arguments: ["app", "--demo=empty"]) == .empty)
        #expect(Demo(arguments: ["app"]) == nil)
        #expect(Demo(arguments: ["app", "--demo=other"]) == nil)
    }
}
