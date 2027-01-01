import Foundation

/// Папка со снимками, которые ждут связи: `<id>.jpg` и рядом ответ `<id>.json`.
public struct PhotoFolder: Sendable {
    private let url: URL

    public init(_ url: URL) {
        self.url = url
    }

    func save(_ image: PreparedImage, for id: UUID) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try image.jpeg.write(to: photoURL(id), options: .atomic)
    }

    /// `nil`: файла нет или он испорчен.
    func image(_ id: UUID) -> PreparedImage? {
        (try? Data(contentsOf: photoURL(id))).flatMap(PreparedImage.init(saved:))
    }

    /// `nil` стирает прошлый ответ: снимок снова ждёт.
    func save(_ outcome: PendingOutcome?, for id: UUID) throws {
        guard let outcome else {
            try? FileManager.default.removeItem(at: file(id, "json"))
            return
        }
        try JSONEncoder().encode(outcome).write(to: file(id, "json"), options: .atomic)
    }

    func outcome(_ id: UUID) -> PendingOutcome? {
        (try? Data(contentsOf: file(id, "json")))
            .flatMap { try? JSONDecoder().decode(PendingOutcome.self, from: $0) }
    }

    /// Убирает файлы снимков, которых уже нет в базе. Чужие файлы не трогает.
    func removeAll(except ids: Set<UUID>) {
        let files =
            (try? FileManager.default.contentsOfDirectory(
                at: url, includingPropertiesForKeys: nil)) ?? []
        for file in files where ["jpg", "json"].contains(file.pathExtension) {
            guard let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent),
                !ids.contains(id)
            else { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }

    func photoURL(_ id: UUID) -> URL { file(id, "jpg") }

    private func file(_ id: UUID, _ type: String) -> URL {
        url.appending(path: "\(id.uuidString).\(type)")
    }
}
