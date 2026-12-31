import KBJUCore
import Observation

/// Ключ, модель и счётчик запросов.
@MainActor
@Observable
final class GeminiStore {
    enum Check: Equatable {
        case none, running, passed
        case failed(String)
    }

    /// Поле ввода. После сохранения пустое: ключ не должен висеть в памяти экрана.
    var input = ""
    /// Последние 4 символа. `nil`: ключа нет.
    private(set) var savedKey: String?
    private(set) var check = Check.none
    private(set) var requestsToday = 0
    private(set) var error: String?
    var model: GeminiModel {
        didSet {
            dependencies.settings.model = model
            // Прошлая проверка была для другой модели.
            cancelCheck()
        }
    }

    private let dependencies: Dependencies
    private var checkNumber = 0

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        model = dependencies.settings.model
    }

    var resetText: String {
        GeminiQuota.resetText(now: dependencies.now(), timeZone: dependencies.timeZone())
    }

    func load() {
        attempt {
            savedKey = try dependencies.secrets.read(.geminiKey).map(GeminiKey.masked)
            requestsToday = try dependencies.journal.requestsToday()
        }
    }

    /// Сохраняет и сразу проверяет. Не прошёл проверку: остаётся, новый ключ может
    /// заработать через минуту.
    func saveKey() async {
        guard let key = GeminiKey.cleaned(input) else {
            error = "Это не похоже на ключ. Скопируй его целиком."
            return
        }
        attempt {
            try dependencies.secrets.save(key, for: .geminiKey)
            input = ""
        }
        guard error == nil else { return }
        load()
        await checkKey()
    }

    func checkKey() async {
        guard let key = try? dependencies.secrets.read(.geminiKey) else { return }
        checkNumber += 1
        let number = checkNumber
        check = .running
        var result = Check.passed
        do throws(VisionError) {
            try await dependencies.checkKey(key, model)
        } catch {
            result = .failed(
                error.text(now: dependencies.now(), timeZone: dependencies.timeZone()))
        }
        // Пока ждали ответ, ключ удалили или сменили модель: ответ уже не про них.
        if number == checkNumber { check = result }
    }

    func deleteKey() {
        cancelCheck()
        attempt { try dependencies.secrets.delete(.geminiKey) }
        if error == nil { savedKey = nil }
    }

    private func cancelCheck() {
        checkNumber += 1
        check = .none
    }

    private func attempt(_ action: () throws -> Void) {
        do {
            try action()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}
