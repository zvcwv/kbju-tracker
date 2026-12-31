import Foundation
import KBJUCore

/// Мелкие настройки. Ключа тут нет: `UserDefaults` не шифруется, ключ лежит в Keychain.
@MainActor
final class AppSettings {
    private let defaults: UserDefaults

    init(_ defaults: UserDefaults) {
        self.defaults = defaults
    }

    var model: GeminiModel {
        // Сохранённой модели могло не стать в новой версии приложения.
        get { defaults.string(forKey: "model").flatMap(GeminiModel.init) ?? .standard }
        set { defaults.set(newValue.rawValue, forKey: "model") }
    }

    var lastExport: Date? {
        get { defaults.object(forKey: "lastExport") as? Date }
        set { defaults.set(newValue, forKey: "lastExport") }
    }
}
