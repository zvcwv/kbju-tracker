import Foundation
import KBJUCore
import Observation

/// Штрихкод с камеры или набранный цифрами.
@MainActor
@Observable
final class BarcodeStore {
    enum State: Equatable {
        case waiting
        case searching(Barcode)
        /// Контрольная цифра не сошлась: в сеть не ходили.
        case wrongCode
        /// Помогает фото этикетки.
        case needsLabel(Barcode, String)
        case failed(Barcode, String)
    }

    var digits = ""
    private(set) var state = State.waiting

    private let dependencies: Dependencies

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    /// `nil`: товара нет, причина в `state`.
    func find(_ text: String) async -> FoodSuggestion? {
        if case .searching = state { return nil }
        guard let code = Barcode(text) else {
            state = .wrongCode
            return nil
        }
        state = .searching(code)
        do {
            let answer = try await dependencies.resolver.barcode(code)
            try Task.checkCancellation()
            switch answer {
            case .found(let food):
                state = .waiting
                return food
            case .noNutrition(let name):
                state = .needsLabel(code, "\(name ?? "Товар") есть в базе, но без КБЖУ")
            case .notFound:
                state = .needsLabel(code, "Этого товара нет в базе")
            }
        } catch CatalogError.cancelled {
            state = .waiting
        } catch is CancellationError {
            state = .waiting
        } catch {
            state = .failed(code, (error as? CatalogError)?.text ?? error.localizedDescription)
        }
        return nil
    }

    func scanAgain() {
        state = .waiting
    }
}
