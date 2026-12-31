import Foundation

/// Имя и версия приложения из Info.plist.
struct AppInfo {
    let name: String
    let versionText: String

    /// Словарь передаётся снаружи, чтобы тест мог подставить свой.
    init(infoDictionary: [String: Any]) {
        name = infoDictionary["CFBundleDisplayName"] as? String ?? "КБЖУ"

        if let version = infoDictionary["CFBundleShortVersionString"] as? String,
            let build = infoDictionary["CFBundleVersion"] as? String
        {
            versionText = "Версия \(version) (\(build))"
        } else {
            versionText = "Версия неизвестна"
        }
    }
}
