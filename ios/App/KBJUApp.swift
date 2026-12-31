import SwiftUI

@main
struct KBJUApp: App {
    @State private var launch = Launch.start()

    var body: some Scene {
        WindowGroup {
            switch launch {
            case .ready(let dependencies):
                RootView(dependencies: dependencies)
            case .failed(let message):
                DatabaseErrorView(message: message, files: Launch.databaseFiles()) {
                    launch = .start()
                }
            }
        }
    }
}

/// Чем закончился запуск.
@MainActor
enum Launch {
    case ready(Dependencies)
    case failed(String)

    static func start() -> Launch {
        do {
            #if DEBUG
                if let demo = Demo(arguments: ProcessInfo.processInfo.arguments) {
                    return .ready(try demo.dependencies())
                }
            #endif
            return .ready(try .live())
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// SQLite держит свежие записи в соседних файлах `-wal` и `-shm`: нужны все три.
    static func databaseFiles(at url: URL = Dependencies.databaseURL) -> [URL] {
        ["", "-wal", "-shm"]
            .map { url.deletingLastPathComponent().appending(path: url.lastPathComponent + $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    }
}
