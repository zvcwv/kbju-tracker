import Foundation
import KBJUCore
import Observation

/// Этикетка: снимок, разбор и вопросы, если что-то непонятно. Догадок нет.
@MainActor
@Observable
final class LabelStore {
    enum Question: Hashable {
        /// На что указаны цифры?
        case basis
        /// Сколько весит порция или упаковка?
        case amount(LabelBasis)
        /// Эти цифры не прочитались.
        case missing([Nutrient])
    }

    private(set) var image: PreparedImage?
    private(set) var state = RecognitionState.idle
    private(set) var question: Question?
    private(set) var error: String?
    var amountText = ""
    var fields: [Nutrient: String] = [:]

    private let dependencies: Dependencies
    /// Код, с которым пришли со сканера: товар запомнится вместе с ним.
    private let barcode: Barcode?
    private var analysis: Analysis<LabelResult>?
    private var answer: LabelAnswer?
    /// Номер снимка в очереди. Пересняли: ответ к нему уже не относится.
    private var queuedID: UUID?

    init(_ dependencies: Dependencies, barcode: Barcode?, queued: PhotoQueue.Item? = nil) {
        self.dependencies = dependencies
        self.barcode = barcode
        guard let queued else { return }
        queuedID = queued.id
        image = dependencies.queue.image(queued.id)
        switch queued.outcome {
        case .label(let answer): analysis = answer
        case .stopped(let reason): state = .failed(.init(text: reason, fix: nil))
        case .photo, .paused, nil: break
        }
    }

    var unit: AmountUnit { analysis?.result.unit ?? .g }

    func use(_ data: Data) async {
        analysis = nil
        queuedID = nil
        clearAnswers()
        image = await PreparedImage.make(from: data)
        state =
            image == nil
            ? .failed(.init(text: "Не удалось открыть снимок", fix: nil)) : .idle
    }

    /// `nil`: нужен ответ на `question` или причина лежит в `state`.
    func analyze() async -> FoodSuggestion? {
        guard let image, state != .running else { return nil }
        clearAnswers()
        state = .running
        do {
            let analysis = try await analysis(of: image)
            try Task.checkCancellation()
            state = .idle
            return next(analysis.result)
        } catch {
            state = RecognitionState(error, dependencies)
            return nil
        }
    }

    func choose(_ basis: LabelBasis) -> FoodSuggestion? {
        answer = LabelAnswer(basis: basis, amount: nil)
        return analysis.flatMap { next($0.result) }
    }

    func answerAmount() -> FoodSuggestion? {
        guard case .amount(let basis) = question, let analysis else { return nil }
        guard let amount = Decimal(userText: amountText), amount > 0 else {
            error = "Впиши вес числом, больше нуля"
            return nil
        }
        answer = LabelAnswer(basis: basis, amount: amount)
        return next(analysis.result)
    }

    func answerMissing() -> FoodSuggestion? {
        guard case .missing(let nutrients) = question, let analysis else { return nil }
        do {
            let wanted = Dictionary(
                uniqueKeysWithValues: nutrients.map { ($0, fields[$0] ?? "") })
            return next(try analysis.result.filled(wanted))
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }

    /// Готовое блюдо или следующий вопрос.
    private func next(_ label: LabelResult) -> FoodSuggestion? {
        error = nil
        switch label.reading(answer: answer) {
        case .unreadable:
            question = nil
            state = .failed(
                .init(text: "Цифры не читаются. Сними ближе и без бликов.", fix: nil))
        case .needsBasis:
            // Уже отвечали, а числа невозможные: значит, ответ был не тот.
            if answer != nil { error = "Так цифры не сходятся. Проверь, на что они указаны." }
            answer = nil
            question = .basis
        case .needsAmount(let basis):
            question = .amount(basis)
        case .ready(let food):
            if let food = dependencies.resolver.label(
                food, analysisID: analysis?.id, barcode: barcode)
            {
                question = nil
                return food
            }
            question = .missing(food.missing)
        }
        return nil
    }

    private func clearAnswers() {
        answer = nil
        question = nil
        error = nil
        amountText = ""
        fields = [:]
    }

    private func analysis(of image: PreparedImage) async throws -> Analysis<LabelResult> {
        if let analysis { return analysis }
        do {
            let analysis = try await dependencies.vision().readLabel(image)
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
