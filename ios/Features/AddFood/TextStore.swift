import Foundation
import KBJUCore
import Observation

/// Экран текста: разбор фразы моделью, совпадения из истории и недавнее.
@MainActor
@Observable
final class TextStore {
    var text = "" {
        didSet { search() }
    }
    private(set) var matches: [FoodSuggestion] = []
    private(set) var recent: [FoodSuggestion] = []
    private(set) var state = RecognitionState.idle

    private let dependencies: Dependencies
    /// Последний ответ модели: за тот же текст лимит второй раз не тратим.
    private var answer: (text: String, analysis: Analysis<TextResult>)?

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    var canAnalyze: Bool {
        state != .running && text.contains { !$0.isWhitespace }
    }

    /// История это подсказка: не прочиталась, экран работает без неё.
    func load() {
        recent = (try? dependencies.history.recentFoods(limit: 10)) ?? []
        search()
    }

    /// `nil`: показать нечего, причина в `state`. Текст остаётся на месте.
    func analyze() async -> [FoodSuggestion]? {
        guard canAnalyze else { return nil }
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        state = .running
        do {
            let analysis = try await analysis(of: text)
            try Task.checkCancellation()
            guard !analysis.result.items.isEmpty else {
                state = .failed(.init(text: "Не нашёл еды в этом тексте", fix: nil))
                return nil
            }
            let foods = try dependencies.resolver.text(analysis)
            state = .idle
            return foods
        } catch {
            state = RecognitionState(error, dependencies)
            return nil
        }
    }

    private func analysis(of text: String) async throws -> Analysis<TextResult> {
        if let answer, answer.text == text { return answer.analysis }
        let analysis = try await dependencies.vision().parseText(
            text, frequentFoods: dependencies.frequentFoods)
        answer = (text, analysis)
        return analysis
    }

    private func search() {
        let query = FoodQuery(text)
        matches = ((try? dependencies.history.searchFoods(query.name)) ?? []).map { food in
            var food = food
            food.grams = query.amount ?? food.grams
            return food
        }
    }
}
