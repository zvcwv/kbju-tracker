import Foundation
import KBJUCore
import Testing

@testable import KBJU

/// Таблица «Без сети и без лимита» из docs/ARCHITECTURE.md, строка за строкой.
@MainActor
struct OfflineTests {
    enum Trouble: CaseIterable {
        case offline, limit

        var error: VisionError {
            switch self {
            case .offline: .offline
            case .limit: .dailyLimit(resetsAt: moment("2026-12-31T17:00:00+09:00"))
            }
        }
    }

    private func dependencies(_ trouble: Trouble) throws -> Dependencies {
        try demoDependencies(
            .day, vision: FakeVision(error: trouble.error),
            catalog: trouble == .offline ? FakeCatalog(error: .offline) : FakeCatalog())
    }

    @Test(arguments: Trouble.allCases)
    func diaryMonthWeightGoalsAndBackupWork(trouble: Trouble) throws {
        let dependencies = try dependencies(trouble)
        let diary = dependencies.diary
        let today = dependencies.today

        #expect(try diary.day(today).total.kcal.wholeText == "1627")
        #expect(try diary.month(today.month).days.contains { $0.entryCount > 0 })
        try diary.setWeight(71, on: today)
        #expect(try diary.weights(from: today, to: today).map(\.kg) == [71])
        try diary.setGoal(Nutrition(kcal: 2800, proteinG: 130, carbsG: 400, fatG: 70))
        #expect(try diary.day(today).goal.kcal == 2800)

        let backup = try BackupCodec.decode(
            BackupCodec.encode(diary.makeBackup(appVersion: "1")))
        let empty = try demoDependencies()
        try empty.diary.importBackup(backup)
        #expect(try empty.diary.day(today).total == diary.day(today).total)
    }

    @Test(arguments: Trouble.allCases)
    func recentFoodAndManualEntryWork(trouble: Trouble) throws {
        let dependencies = try dependencies(trouble)
        let before = try dependencies.diary.day(dependencies.today).entries.count

        let recent = try #require(dependencies.history.recentFoods(limit: 1).first)
        #expect(AddFlow(.food(recent), dependencies).confirm?.save() == true)

        let flow = AddFlow(.text, dependencies)
        var form = FoodForm(name: "Борщ", amount: "300")
        form.kcal = "50"
        flow.enterManually()
        flow.submit(try form.checked(), for: .manual(name: "", amount: ""))
        #expect(flow.confirm?.save() == true)

        #expect(try dependencies.diary.day(dependencies.today).entries.count == before + 2)
    }

    @Test func offlineBarcodeKnowsOnlyScannedProducts() async throws {
        let code = CatalogProduct.sample.barcode
        let fresh = BarcodeStore(try dependencies(.offline))
        #expect(await fresh.find(code.digits) == nil)
        #expect(fresh.state == .failed(code, "Нет связи с базой товаров"))

        // Тот же дневник: один раз со связью, потом без неё.
        var dependencies = try demoDependencies()
        #expect(await BarcodeStore(dependencies).find(code.digits) != nil)
        let diary = try #require(dependencies.diary as? LocalDiaryStore)
        dependencies.resolver = FoodResolver(
            memory: diary, catalog: FakeCatalog(error: .offline))
        #expect(await BarcodeStore(dependencies).find(code.digits)?.name == "Shin Ramyun")
    }

    @Test func barcodeDoesNotNeedTheLimit() async throws {
        let store = BarcodeStore(try dependencies(.limit))
        #expect(await store.find(CatalogProduct.sample.barcode.digits) != nil)
    }

    @Test func offlinePhotoAndLabelCanWait() async throws {
        let dependencies = try dependencies(.offline)
        let failure = RecognitionState.failed(
            .init(text: "Нет связи с Gemini", fix: .connection))

        let photo = PhotoStore(dependencies)
        await photo.use(onePhoto)
        #expect(await photo.analyze() == nil)
        #expect(photo.state == failure)
        AddFlow(.photo, dependencies).postpone(try #require(photo.image), .photo)

        let label = LabelStore(dependencies, barcode: nil)
        await label.use(onePhoto)
        #expect(await label.analyze() == nil)
        #expect(label.state == failure)
        AddFlow(.label, dependencies).postpone(try #require(label.image), .label)

        #expect(dependencies.queue.items.count == 2)
    }

    /// Ждать до завтра незачем: понятная ошибка, снимок на месте, рядом ручной ввод.
    @Test func photoAndLabelExplainTheLimit() async throws {
        let dependencies = try dependencies(.limit)
        let now = dependencies.now()
        let text = Trouble.limit.error.text(now: now, timeZone: dependencies.timeZone())

        let photo = PhotoStore(dependencies)
        await photo.use(onePhoto)
        #expect(await photo.analyze() == nil)
        #expect(photo.state == .failed(.init(text: text, fix: nil)))
        #expect(photo.image != nil)

        let label = LabelStore(dependencies, barcode: nil)
        await label.use(onePhoto)
        #expect(await label.analyze() == nil)
        #expect(label.state == .failed(.init(text: text, fix: nil)))
    }

    @Test(arguments: Trouble.allCases)
    func textStillSearchesHistory(trouble: Trouble) async throws {
        let store = TextStore(try dependencies(trouble))
        store.text = "рис"

        #expect(await store.analyze() == nil)

        #expect(store.text == "рис")
        #expect(store.matches.contains { $0.name == "Рис" })
    }
}
