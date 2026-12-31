import Foundation

/// Имя, версия и контакт из Info.plist.
struct AppInfo {
    let name: String
    let version: String
    let versionText: String
    /// Почта для Open Food Facts из `Local.xcconfig`. Может быть пустой.
    let contact: String?

    /// Словарь передаётся снаружи, чтобы тест мог подставить свой.
    init(infoDictionary: [String: Any]) {
        name = infoDictionary["CFBundleDisplayName"] as? String ?? "КБЖУ"
        contact = infoDictionary["OFFContact"] as? String
        version = infoDictionary["CFBundleShortVersionString"] as? String ?? "0"

        if version != "0", let build = infoDictionary["CFBundleVersion"] as? String {
            versionText = "Версия \(version) (\(build))"
        } else {
            versionText = "Версия неизвестна"
        }
    }
}
