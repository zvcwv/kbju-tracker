import Foundation
import Testing

@testable import KBJUCore

@MainActor
struct PhotoQueueTests {
    private let store = MemoryPendingStore()
    private let folder = PhotoFolder(
        FileManager.default.temporaryDirectory.appending(path: "kbju-queue-\(UUID().uuidString)"))
    private let vision = ScriptedVision()
    private let clock = QueueClock()

    /// Новая очередь на тех же базе и папке: как после перезапуска приложения.
    private func makeQueue(isLoaded: Bool = true) throws -> PhotoQueue {
        let queue = PhotoQueue(
            store: store, folder: folder, vision: { vision }, frequentFoods: { ["Рис"] },
            now: { clock.now }, timeZone: { TimeZone(identifier: "Asia/Seoul") ?? .gmt })
        if isLoaded { try queue.load() }
        return queue
    }

    @discardableResult
    private func add(
        _ queue: PhotoQueue, _ kind: PendingPhoto.Kind = .photo, minutesAgo: Double = 0
    ) throws -> UUID {
        let photo = PendingPhoto(
            id: UUID(), kind: kind, scaleGrams: nil,
            eatenAt: clock.now.addingTimeInterval(-60 * minutesAgo))
        try queue.add(photo, tinyPhoto())
        return photo.id
    }

    // MARK: Обрыв

    @Test func photoWaitsUntilConnectionReturns() async throws {
        let queue = try makeQueue()
        try add(queue)
        await vision.fail(.offline)

        await queue.run()
        let waiting = try #require(queue.items.first)
        #expect(!waiting.isReady)
        #expect(queue.text(for: waiting) == "Распознаю, когда появится связь")

        await queue.run()
        let ready = try #require(queue.items.first)
        #expect(ready.isReady)
        #expect(queue.text(for: ready) == "Готово. Проверь и запиши")
    }

    /// Нет связи у одного, значит, нет и у остальных: лишних запросов не делаем.
    @Test func brokenConnectionStopsTheWholeRun() async throws {
        let queue = try makeQueue()
        try add(queue)
        try add(queue, .label)
        await vision.fail(.timeout)

        await queue.run()

        #expect(await vision.requests == 1)
        #expect(queue.items.allSatisfy { !$0.isReady && !$0.isRunning })
    }

    // MARK: Перезапуск

    @Test func photoSurvivesRestart() async throws {
        let id = try add(try makeQueue(), .label)

        // Список ещё никто не читал, а связь уже есть.
        let queue = try makeQueue(isLoaded: false)
        await queue.run()
        #expect(queue.items.map(\.id) == [id])
        #expect(try queue.image(id) == tinyPhoto())
        #expect(queue.items.first?.isReady == true)
    }

    @Test func answerSurvivesRestartWithoutSecondRequest() async throws {
        let first = try makeQueue()
        try add(first)
        await first.run()

        let queue = try makeQueue()
        await queue.run()

        #expect(queue.items == first.items)
        #expect(queue.items.first?.isReady == true)
        #expect(await vision.requests == 1)
    }

    // MARK: Лимит

    @Test func dailyLimitPausesEvenAfterRestart() async throws {
        let reset = clock.now.addingTimeInterval(3600)
        let first = try makeQueue()
        try add(first)
        try add(first)
        await vision.fail(.dailyLimit(resetsAt: reset))
        await first.run()

        let queue = try makeQueue()
        await queue.run()
        #expect(await vision.requests == 1)
        #expect(queue.pausedUntil == reset)
        for item in queue.items {
            #expect(
                queue.text(for: item) == "Лимит на сегодня кончился. Распознаю в 20:30")
        }

        // Лимит обновился.
        clock.now = reset
        await queue.run()
        #expect(queue.pausedUntil == nil)
        #expect(queue.items.allSatisfy { $0.isReady })
        #expect(await vision.requests == 3)
    }

    @Test func otherErrorsAreNotRepeatedByTheQueue() async throws {
        let queue = try makeQueue()
        try add(queue, minutesAgo: 5)
        try add(queue)
        await vision.fail(.blocked)

        await queue.run()
        await queue.run()

        // Второй снимок из-за первого не страдает.
        #expect(await vision.requests == 2)
        let stopped = try #require(queue.items.first)
        #expect(queue.text(for: stopped) == "Модель отказалась разбирать запрос")
        #expect(queue.items.last?.isReady == true)
    }

    // MARK: Без дублей

    @Test func simultaneousRunsSendOneRequest() async throws {
        let queue = try makeQueue()
        try add(queue)

        async let first: Void = queue.run()
        async let second: Void = queue.run()
        _ = await (first, second)

        #expect(await vision.requests == 1)
        #expect(queue.items.count == 1)
    }

    @Test func openedPhotoIsLeftToTheUser() async throws {
        let queue = try makeQueue()
        let id = try add(queue)
        queue.hold(id)
        await queue.run()
        #expect(await vision.requests == 0)

        // Пользователь распознал сам, но не записал: второй запрос не нужен.
        queue.keep(.photo(Analysis(id: UUID(), result: .sample)), for: id)
        queue.release()
        await queue.run()
        #expect(await vision.requests == 0)
        #expect(queue.items.first?.isReady == true)
    }

    /// Переснял или поправил вес: снимок тот же по номеру, старый ответ не годится.
    @Test func replacedPhotoWaitsAgain() async throws {
        let queue = try makeQueue()
        let id = try add(queue)
        await queue.run()
        var photo = try #require(queue.items.first?.photo)
        photo.scaleGrams = 300

        try queue.add(photo, tinyPhoto())

        #expect(queue.items.map(\.photo) == [photo])
        #expect(queue.items.first?.outcome == nil)
        #expect(folder.outcome(id) == nil)
    }

    @Test func errorInTheOpenedWindowIsRemembered() throws {
        let queue = try makeQueue()
        let id = try add(queue)

        queue.keep(.blocked, for: id)
        // Закрыли окно посреди следующей попытки.
        queue.keep(.cancelled, for: id)
        #expect(queue.items.first?.outcome != nil)

        queue.keep(.offline, for: id)
        #expect(queue.items.first?.outcome == nil)
    }

    @Test func photoDeletedDuringRequestDoesNotComeBack() async throws {
        let queue = try makeQueue()
        let id = try add(queue)
        await vision.beforeAnswer { try? queue.remove(id) }

        await queue.run()

        #expect(queue.items.isEmpty)
        #expect(folder.image(id) == nil)
        #expect(folder.outcome(id) == nil)
    }

    // MARK: Плохой снимок

    @Test func photoWithoutFoodAndLostFileAreExplained() async throws {
        let queue = try makeQueue()
        try add(queue, minutesAgo: 5)
        let lost = try add(queue)
        await vision.answer(PhotoResult(isFood: false, items: []))
        try FileManager.default.removeItem(at: folder.photoURL(lost))

        await queue.run()

        #expect(
            queue.items.map { queue.text(for: $0) } == [
                "На снимке не видно еды",
                "Снимок не открылся. Удали его и впиши еду вручную.",
            ])
        #expect(await vision.requests == 1)
    }
}

@MainActor
private final class QueueClock {
    /// 31.12.2026, 19:30 в Сеуле.
    var now = Date(timeIntervalSince1970: 1_798_713_000)
}

@MainActor
private final class MemoryPendingStore: PendingPhotoStore {
    private var photos: [PendingPhoto] = []

    func pendingPhotos() throws -> [PendingPhoto] { photos }
    func addPending(_ photo: PendingPhoto) throws {
        photos.removeAll { $0.id == photo.id }
        photos.append(photo)
    }
    func removePending(_ id: UUID) throws { photos.removeAll { $0.id == id } }
}

/// Считает запросы. Один раз отвечает заданной ошибкой, дальше всё хорошо.
private actor ScriptedVision: FoodVision {
    private(set) var requests = 0
    private var error: VisionError?
    private var photo = PhotoResult.sample
    private var hook: (@MainActor @Sendable () -> Void)?

    func fail(_ error: VisionError) { self.error = error }
    func answer(_ photo: PhotoResult) { self.photo = photo }
    func beforeAnswer(_ hook: @escaping @MainActor @Sendable () -> Void) { self.hook = hook }

    func analyzePhoto(
        _ image: PreparedImage, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<PhotoResult> {
        try await count()
        return Analysis(id: UUID(), result: photo)
    }

    func readLabel(_ image: PreparedImage) async throws(VisionError) -> Analysis<LabelResult> {
        try await count()
        return Analysis(id: UUID(), result: .sample)
    }

    func parseText(
        _ text: String, frequentFoods: [String]
    ) async throws(VisionError) -> Analysis<TextResult> {
        throw .badResponse
    }

    private func count() async throws(VisionError) {
        requests += 1
        await hook?()
        if let error {
            self.error = nil
            throw error
        }
    }
}
