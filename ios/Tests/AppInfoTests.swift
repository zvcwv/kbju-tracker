import Foundation
import Testing

@testable import KBJU

struct AppInfoTests {
    @Test func versionTextShowsVersionAndBuild() {
        let info = AppInfo(infoDictionary: [
            "CFBundleDisplayName": "КБЖУ",
            "CFBundleShortVersionString": "1.2.0",
            "CFBundleVersion": "7",
        ])

        #expect(info.name == "КБЖУ")
        #expect(info.versionText == "Версия 1.2.0 (7)")
    }

    @Test func missingValuesDoNotCrash() {
        let info = AppInfo(infoDictionary: [:])

        #expect(info.name == "КБЖУ")
        #expect(info.versionText == "Версия неизвестна")
    }

    /// Ловит поломку project.yml или xcconfig: собранное приложение осталось без имени или версии.
    @Test func builtAppHasNameAndVersion() throws {
        let dictionary = try #require(Bundle.main.infoDictionary)

        #expect(dictionary["CFBundleDisplayName"] as? String == "КБЖУ")
        #expect(dictionary["CFBundleShortVersionString"] as? String != nil)
        #expect(dictionary["CFBundleVersion"] as? String != nil)
    }
}
