import Foundation
import KBJUCore
import Observation

/// Фото порции: снимок, вес с кухонных весов и разбор.
@MainActor
@Observable
final class PhotoStore {
    private(set) var image: PreparedImage?
    /// Вес всей еды на тарелке. Пусто: вес оценит модель.
    var scaleWeight = ""
    private(set) var state = RecognitionState.idle

    private let dependencies: Dependencies
    /// Ответ для текущего снимка. Поправил вес: второй запрос не нужен.
    private var analysis: Analysis<PhotoResult>?
    /// Номер снимка в очереди. Пересняли: ответ к нему уже не относится.
    private var queuedID: UUID?

    init(_ dependencies: Dependencies, queued: PhotoQueue.Item? = nil) {
        self.dependencies = dependencies
        guard let queued else { return }
        queuedID = queued.id
        image = dependencies.queue.image(queued.id)
        scaleWeight = queued.photo.scaleGrams?.shortText ?? ""
        switch queued.outcome {
        case .photo(let answer): analysis = answer
        case .stopped(let reason): state = .failed(.init(text: reason, fix: nil))
        case .label, .paused, nil: break
        }
    }

    /// Вес с весов. `nil`: не вписан или это не число.
    var scaleGrams: Decimal? {
        Decimal(userText: scaleWeight).flatMap { $0 > 0 ? $0 : nil }
    }

    func use(_ data: Data) async {
        analysis = nil
        queuedID = nil
        image = await PreparedImage.make(from: data)
        state =
            image == nil
            ? .failed(.init(text: "Не удалось открыть снимок", fix: nil)) : .idle
    }

    /// `nil`: показать нечего, причина в `state`. Снимок остаётся на месте.
    func analyze() async -> [FoodSuggestion]? {
        guard let image, state != .running else { return nil }
        let weight = scaleGrams
        if weight == nil, scaleWeight.contains(where: { !$0.isWhitespace }) {
            state = .failed(.init(text: "Проверь вес с весов: нужно число", fix: nil))
            return nil
        }

        state = .running
        do {
            let analysis = try await analysis(of: image)
            try Task.checkCancellation()
            guard !analysis.result.items.isEmpty else {
                state = .failed(.init(text: "На снимке не видно еды", fix: nil))
                return nil
            }
            let foods = try dependencies.resolver.photo(analysis, scaleGrams: weight)
            state = .idle
            return foods
        } catch {
            state = RecognitionState(error, dependencies)
            return nil
        }
    }

    private func analysis(of image: PreparedImage) async throws -> Analysis<PhotoResult> {
        if let analysis { return analysis }
        do {
            let analysis = try await dependencies.vision().analyzePhoto(
                image, frequentFoods: dependencies.frequentFoods)
            // Пока ждали ответ, снимок могли заменить.
            if self.image == image { self.analysis = analysis }
            if let queuedID { dependencies.queue.keep(PendingOutcome(analysis), for: queuedID) }
            return analysis
        } catch {
            if let queuedID { dependencies.queue.keep(error, for: queuedID) }
            throw error
        }
    }
}

extension PreparedImage {
    /// Сжимает снимок не в главном потоке: 48 мегапикселей подвесили бы экран.
    @concurrent
    nonisolated static func make(from data: Data) async -> PreparedImage? {
        try? ImagePreparation.prepare(data)
    }
}
