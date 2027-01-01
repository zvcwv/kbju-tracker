import SwiftUI

/// Вкладки приложения.
struct RootView: View {
    let dependencies: Dependencies
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("Сегодня", systemImage: "circle.circle") {
                TodayView(dependencies)
            }
            Tab("Месяц", systemImage: "calendar") {
                MonthView(dependencies)
            }
            Tab("Настройки", systemImage: "gearshape") {
                SettingsView(dependencies)
            }
        }
        .task {
            for await isOnline in dependencies.connection() where isOnline {
                await dependencies.queue.run()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Связь могла вернуться, а лимит обновиться, пока приложение спало.
            if phase == .active { Task { await dependencies.queue.run() } }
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
