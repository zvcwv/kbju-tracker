import SwiftUI

/// Вкладки приложения. «Месяц» появится в фазе 5.
struct RootView: View {
    let dependencies: Dependencies

    var body: some View {
        TabView {
            Tab("Сегодня", systemImage: "circle.circle") {
                TodayView(dependencies)
            }
            Tab("Настройки", systemImage: "gearshape") {
                SettingsView(dependencies)
            }
        }
    }
}

#if DEBUG
    #Preview {
        if let dependencies = try? Demo.day.dependencies() {
            RootView(dependencies: dependencies)
        }
    }
#endif
