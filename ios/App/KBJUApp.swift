import SwiftUI

@main
struct KBJUApp: App {
    private let info = AppInfo(infoDictionary: Bundle.main.infoDictionary ?? [:])

    var body: some Scene {
        WindowGroup {
            WelcomeView(info: info)
        }
    }
}
