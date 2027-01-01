import Foundation
import Observation

/// Снимки, сделанные без связи. Распознаёт их по одному, когда связь появилась.
/// В дневник сама ничего не пишет: ответ ждёт, пока пользователь его проверит.
@MainActor
@Observable
public final class PhotoQueue {
    public struct Item: Identifiable, Equatable {
        public let photo: PendingPhoto
        public fileprivate(set) var outcome: PendingOutcome?
        public fileprivate(set) var isRunning = false

        public var id: UUID { photo.id }

        /// Ответ есть, осталось проверить и записать.
        public var isReady: Bool {
            switch outcome {
            case .photo, .label: true
            case .paused, .stopped, nil: false
            }
        }

        fileprivate var isWaiting: Bool {
            switch outcome {
            case .paused, nil: !isRunning
            case .photo, .label, .stopped: false
            }
        }
    }

    public private(set) var items: [Item] = []

    private let store: any PendingPhotoStore
    private let folder: PhotoFolder
    private let vision: () -> any FoodVision
    private let frequentFoods: () -> [String]
    private let now: () -> Date
    private let timeZone: () -> TimeZone

    private var isRunning = false
    private var wantsAnotherRun = false
    /// Снимок, который открыт в окне добавления: его судьбу решает пользователь.
    private var held: UUID?

    public init(
        store: any PendingPhotoStore, folder: PhotoFolder, vision: @escaping () -> any FoodVision,
        frequentFoods: @escaping () -> [String], now: @escaping () -> Date,
        timeZone: @escaping () -> TimeZone
    ) {
        self.store = store
        self.folder = folder
        self.vision = vision
        self.frequentFoods = frequentFoods
        self.now = now
        self.timeZone = timeZone
    }

    /// Сверяет список с базой. После «Записать» снимка в базе уже нет, тогда уходит и файл.
    public func load() throws {
        let photos = try store.pendingPhotos()
        let known = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        items = photos.map { photo in
            guard let item = known[photo.id] else {
                return Item(photo: photo, outcome: folder.outcome(photo.id))
            }
            return Item(photo: photo, outcome: item.outcome, isRunning: item.isRunning)
        }
        folder.removeAll(except: Set(photos.map(\.id)))
    }

    /// Сначала файл, потом строка в базе: строки без снимка не бывает.
    /// Снимок с тем же номером заменяется, прошлый ответ к нему уже не относится.
    public func add(_ photo: PendingPhoto, _ image: PreparedImage) throws {
        try folder.save(image, for: photo.id)
        try store.addPending(photo)
        keep(nil, for: photo.id)
        try load()
    }

    public func remove(_ id: UUID) throws {
        try store.removePending(id)
        try load()
    }

    public func image(_ id: UUID) -> PreparedImage? {
        folder.image(id)
    }

    /// Ответ, который пользователь получил сам, в открытом окне. `nil`: снимок снова ждёт.
    public func keep(_ outcome: PendingOutcome?, for id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].outcome = outcome
        // Не записалось: ответ есть в памяти, а после перезапуска снимок распознается снова.
        try? folder.save(outcome, for: id)
    }

    /// То же для ошибки. Закрыл окно посреди запроса: ничего не изменилось.
    public func keep(_ error: VisionError, for id: UUID) {
        guard error != .cancelled else { return }
        keep(PendingOutcome(error, now: now(), timeZone: timeZone()), for: id)
    }

    /// Пока снимок открыт, очередь его не трогает.
    public func hold(_ id: UUID) {
        held = id
    }

    public func release() {
        held = nil
    }

    /// Когда лимит снова появится. `nil`: очередь не на паузе.
    public var pausedUntil: Date? {
        items.compactMap { item -> Date? in
            if case .paused(let until) = item.outcome, until > now() { return until }
            return nil
        }.max()
    }

    /// Зовут, когда появилась связь или открыли приложение. Один снимок это один запрос,
    /// сколько бы раз ни позвали.
    public func run() async {
        guard !isRunning else {
            wantsAnotherRun = true
            return
        }
        isRunning = true
        defer { isRunning = false }
        // Связь могла появиться раньше, чем открылся первый экран. Не прочиталось: об этом
        // скажет экран «Сегодня», он читает список сам.
        try? load()
        repeat {
            wantsAnotherRun = false
            await drain()
        } while wantsAnotherRun
    }

    private func drain() async {
        while pausedUntil == nil,
            let item = items.first(where: { $0.isWaiting && $0.id != held })
        {
            change(item.id) { $0.isRunning = true }
            let outcome = await analyze(item.photo)
            // Пока ждали ответ, снимок могли удалить: тогда эти строки ничего не меняют.
            change(item.id) { $0.isRunning = false }
            // Связи нет: следующий снимок сейчас тоже не уйдёт.
            guard let outcome else { return }
            keep(outcome, for: item.id)
        }
    }

    private func change(_ id: UUID, _ edit: (inout Item) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        edit(&items[index])
    }

    /// `nil`: нет связи, снимок ждёт дальше.
    private func analyze(_ photo: PendingPhoto) async -> PendingOutcome? {
        guard let image = folder.image(photo.id) else {
            return .stopped("Снимок не открылся. Удали его и впиши еду вручную.")
        }
        do {
            switch photo.kind {
            case .photo:
                let answer = try await vision().analyzePhoto(image, frequentFoods: frequentFoods())
                return answer.result.items.isEmpty
                    ? .stopped("На снимке не видно еды") : .photo(answer)
            case .label:
                return .label(try await vision().readLabel(image))
            }
        } catch {
            return PendingOutcome(error, now: now(), timeZone: timeZone())
        }
    }
}

extension PhotoQueue {
    /// Строка на карточке под названием снимка.
    public func text(for item: Item) -> String {
        if item.isRunning { return "Распознаю…" }
        switch item.outcome {
        case .photo, .label: return "Готово. Проверь и запиши"
        case .stopped(let reason): return reason
        case .paused, nil: break
        }
        guard let pausedUntil else { return "Распознаю, когда появится связь" }
        let time = ClockTime.soon(pausedUntil, now: now(), timeZone: timeZone())
        return "Лимит на сегодня кончился. Распознаю \(time)"
    }
}
