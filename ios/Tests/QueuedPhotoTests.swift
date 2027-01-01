import Foundation
import KBJUCore
import Testing

@testable import KBJU

/// Снимок от «появится связь» до записи в дневнике.
@MainActor
struct QueuedPhotoTests {
    private let yesterday = moment("2026-12-30T08:15:00+09:00")

    /// Снимок в очереди и окно, открытое с него.
    private func opened(
        _ dependencies: Dependencies, _ kind: PendingPhoto.Kind = .photo,
        outcome: PendingOutcome? = nil
    ) async throws -> AddFlow {
        let photo = PendingPhoto(id: UUID(), kind: kind, scaleGrams: 300, eatenAt: yesterday)
        let image = try #require(await PreparedImage.make(from: onePhoto))
        try dependencies.queue.add(photo, image)
        dependencies.queue.keep(outcome, for: photo.id)
        return AddFlow(.pending(try #require(dependencies.queue.items.first)), dependencies)
    }

    @Test func postponedPhotoKeepsWeightAndTime() async throws {
        let dependencies = try demoDependencies(vision: FakeVision(error: .offline))
        let store = PhotoStore(dependencies)
        await store.use(onePhoto)
        store.scaleWeight = "412,5"
        let flow = AddFlow(.photo, dependencies)

        flow.postpone(try #require(store.image), .photo, scaleGrams: store.scaleGrams)
        // Второе касание, пока окно уезжает.
        flow.postpone(try #require(store.image), .photo, scaleGrams: store.scaleGrams)

        #expect(flow.isFinished)
        let item = try #require(dependencies.queue.items.first)
        #expect(dependencies.queue.items.count == 1)
        #expect(item.photo.scaleGrams == Decimal(string: "412.5"))
        #expect(item.photo.eatenAt == dependencies.now())
        #expect(dependencies.queue.image(item.id) == store.image)
    }

    @Test func photoForAPastDayStaysInThatDay() async throws {
        let dependencies = try demoDependencies()
        let image = try #require(await PreparedImage.make(from: onePhoto))

        AddFlow(.label, dependencies, day: dayKey("2026-12-29")).postpone(image, .label)

        let photo = try #require(dependencies.queue.items.first?.photo)
        #expect(photo.kind == .label)
        #expect(DayKey(date: photo.eatenAt, timeZone: dependencies.timeZone()).day == 29)
    }

    @Test func readyAnswerNeedsNoRequestAndLandsInItsDay() async throws {
        let vision = CountingVision()
        let dependencies = try demoDependencies(vision: vision)
        let flow = try await opened(
            dependencies, outcome: .photo(Analysis(id: UUID(), result: .sample)))
        let store = PhotoStore(dependencies, queued: flow.queued)
        #expect(store.scaleWeight == "300")

        // Мимо кнопки «Распознать» только в первый раз: назад вернуться можно.
        #expect(flow.takesReadyAnswer())
        #expect(!flow.takesReadyAnswer())
        flow.review(try #require(await store.analyze()))
        #expect(await vision.requests == 0)
        #expect(try !dependencies.diary.hasEntries())

        let confirm = try #require(flow.confirm)
        #expect(confirm.draft.meal == .breakfast)
        #expect(confirm.save())

        try dependencies.queue.load()
        #expect(dependencies.queue.items.isEmpty)
        #expect(try dependencies.diary.day(dayKey("2026-12-30")).total.kcal == 390)
        #expect(try dependencies.diary.day(dependencies.today).entries.isEmpty)
    }

    /// Снимок так и не распознали, еду вписали руками: в очереди он больше не нужен.
    @Test func manualEntryAlsoClosesThePhoto() async throws {
        let dependencies = try demoDependencies()
        let flow = try await opened(dependencies, .label, outcome: .stopped("Причина"))
        #expect(!flow.takesReadyAnswer())
        #expect(
            LabelStore(dependencies, barcode: nil, queued: flow.queued).state
                == .failed(.init(text: "Причина", fix: nil)))

        var form = FoodForm(name: "Рис", amount: "200")
        form.kcal = "130"
        flow.enterManually()
        flow.submit(try form.checked(), for: .manual(name: "", amount: ""))
        #expect(flow.confirm?.save() == true)

        #expect(try dependencies.diary.day(dayKey("2026-12-30")).entries.map(\.name) == ["Рис"])
        try dependencies.queue.load()
        #expect(dependencies.queue.items.isEmpty)
    }

    /// Распознал сам, посмотрел и закрыл: второй раз платить запросом не надо.
    @Test func answerFromTheOpenedWindowIsKept() async throws {
        let vision = CountingVision()
        let dependencies = try demoDependencies(vision: vision)
        for kind in [PendingPhoto.Kind.photo, .label] {
            let flow = try await opened(dependencies, kind)
            switch kind {
            case .photo: _ = await PhotoStore(dependencies, queued: flow.queued).analyze()
            case .label:
                _ = await LabelStore(dependencies, barcode: nil, queued: flow.queued).analyze()
            }
            #expect(dependencies.queue.items.first?.isReady == true)
            await dependencies.queue.run()
            flow.deleteQueued()
            #expect(flow.isFinished)
            #expect(dependencies.queue.items.isEmpty)
        }
        #expect(await vision.requests == 2)
    }

    /// Открыл снимок из очереди и переснял: ответ относится к новому, а не к старому.
    @Test func answerForANewPhotoIsNotGivenToTheOldOne() async throws {
        let dependencies = try demoDependencies()
        let flow = try await opened(dependencies)
        let store = PhotoStore(dependencies, queued: flow.queued)
        await store.use(onePhoto)

        #expect(await store.analyze() != nil)
        #expect(dependencies.queue.items.first?.outcome == nil)
    }

    @Test func failureInTheOpenedWindowIsRemembered() async throws {
        let dependencies = try demoDependencies(vision: FakeVision(error: .blocked))
        let flow = try await opened(dependencies)

        #expect(await PhotoStore(dependencies, queued: flow.queued).analyze() == nil)

        let item = try #require(dependencies.queue.items.first)
        #expect(dependencies.queue.text(for: item) == "Модель отказалась разбирать запрос")
    }

    @Test func todayShowsTheQueueAndPastDaysDoNot() throws {
        let dependencies = try Demo.queue.dependencies()
        func store(_ queue: PhotoQueue?) -> TodayStore {
            TodayStore(
                diary: dependencies.diary, history: dependencies.history, queue: queue,
                day: { dependencies.today })
        }
        let today = store(dependencies.queue)
        let past = store(nil)
        today.load()
        past.load()

        #expect(today.error == nil)
        #expect(
            today.pending.map { today.text(for: $0) } == [
                "Готово. Проверь и запиши", "Распознаю, когда появится связь",
                "Модель отказалась разбирать запрос",
            ])
        #expect(past.pending.isEmpty)
    }
}
