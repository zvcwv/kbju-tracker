import Foundation
import KBJUCore
import Observation

/// Короткие подписи на главном экране настроек.
@MainActor
@Observable
final class SettingsStore {
    private(set) var goalText = ""
    private(set) var keyText = ""
    private(set) var error: String?

    private let dependencies: Dependencies

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    var versionText: String { dependencies.info.versionText }

    func load() {
        do {
            let goal = try dependencies.diary.day(dependencies.today).goal
            goalText = "\(goal.kcal.wholeText) ккал, белок \(goal.proteinG.wholeText) г"
            let hasKey = try dependencies.secrets.read(.geminiKey) != nil
            keyText = hasKey ? "Ключ добавлен" : "Нет ключа"
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}
