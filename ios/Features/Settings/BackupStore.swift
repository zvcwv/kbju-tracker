import Foundation
import KBJUCore
import Observation

/// Экспорт и импорт дневника файлом JSON.
@MainActor
@Observable
final class BackupStore {
    struct Preview: Identifiable {
        let id = UUID()
        let backup: Backup
        let changes: BackupMerge
        let madeOn: String
    }

    /// Готовый файл: пока он есть, открыто окно сохранения.
    var exported: BackupFile?
    /// Прочитанный файл: пока он есть, открыт предпросмотр.
    var preview: Preview?
    private(set) var reminder: BackupReminder?
    private(set) var message: String?
    var error: String?

    private let dependencies: Dependencies

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    var fileName: String { BackupCodec.fileName(for: dependencies.today) }

    /// Ошибку внутри системного меню не видно, поэтому экран показывает её сам.
    var table: DiaryTable {
        DiaryTable(name: "kbju-\(dependencies.today).csv") {
            do {
                return try self.dependencies.diary.exportCSV()
            } catch {
                self.error = error.localizedDescription
                throw error
            }
        }
    }

    func load() {
        attempt {
            reminder = BackupReminder(
                lastExport: dependencies.settings.lastExport,
                hasEntries: try dependencies.diary.hasEntries(),
                now: dependencies.now(), timeZone: dependencies.timeZone())
        }
    }

    func makeFile() {
        message = nil
        attempt {
            exported = BackupFile(
                data: try BackupCodec.encode(
                    dependencies.diary.makeBackup(appVersion: dependencies.info.version)))
        }
    }

    /// Дата ставится только тут: «открыл окно и передумал» это не экспорт.
    func finishExport(_ result: Result<URL, any Error>) {
        exported = nil
        attempt {
            _ = try result.get()
            dependencies.settings.lastExport = dependencies.now()
            message = "Дневник сохранён"
        }
        load()
    }

    func open(_ result: Result<URL, any Error>) async {
        message = nil
        do {
            let data = try await Self.read(try result.get())
            let backup = try BackupCodec.decode(data)
            preview = Preview(
                backup: backup, changes: try dependencies.diary.previewImport(backup),
                madeOn: DayKey(date: backup.exportedAt, timeZone: dependencies.timeZone())
                    .titleWithYear
            )
        } catch {
            self.error = error.localizedDescription
        }
    }

    func confirmImport() {
        guard let backup = preview?.backup else { return }
        preview = nil
        attempt {
            let changes = try dependencies.diary.importBackup(backup)
            message = "Готово: добавлено \(changes.added), обновлено \(changes.updated)"
        }
        load()
    }

    private func attempt(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Файл из iCloud Drive может ещё не скачаться: координатор его дождётся.
    /// Не в главном потоке, иначе экран замрёт.
    @concurrent
    private static func read(_ url: URL) async throws -> Data {
        // Файл лежит вне папки приложения, доступ к нему временный.
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

        var coordinationError: NSError?
        var result: Result<Data, any Error>?
        NSFileCoordinator().coordinate(readingItemAt: url, error: &coordinationError) { url in
            result = Result { try Data(contentsOf: url) }
        }
        if let coordinationError { throw coordinationError }
        guard let result else { throw CocoaError(.fileReadUnknown) }
        return try result.get()
    }
}
