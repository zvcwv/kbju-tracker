import Foundation
import KBJUCore
import OSLog
import SwiftData

/// Всё, что нужно экранам. Собирается один раз при запуске.
/// Экраны видят только протоколы, поэтому не знают, настоящие это части или поддельные.
@MainActor
struct Dependencies {
    let diary: any DiaryStore
    let history: any FoodHistory
    let journal: any AnalysisJournal
    /// Снимки, которые ждут связи.
    var queue: PhotoQueue
    /// Есть ли связь: сейчас и при каждой перемене.
    let connection: () -> AsyncStream<Bool>
    var resolver: FoodResolver
    let secrets: any SecretStore
    let settings: AppSettings
    /// Функция, а не значение: модель меняется в настройках.
    var vision: () -> any FoodVision
    let checkKey: (String, GeminiModel) async throws(VisionError) -> Void
    let info: AppInfo
    let now: () -> Date
    let timeZone: () -> TimeZone

    var today: DayKey { DayKey(date: now(), timeZone: timeZone()) }

    /// Частые блюда для подсказки модели. Не прочитались: модель справится и без них.
    var frequentFoods: [String] { (try? history.frequentFoods(limit: 15)) ?? [] }
}

extension Dependencies {
    /// Файл дневника. Не менять: по новому адресу приложение увидит пустой дневник.
    static let databaseURL = URL.applicationSupportDirectory.appending(path: "Diary/diary.store")

    /// Папка снимков из очереди, рядом с базой.
    static func photosURL(nextTo databaseURL: URL) -> URL {
        databaseURL.deletingLastPathComponent().appending(path: "Photos")
    }

    /// Настоящие части. Бросает ошибку, если база не открылась. Файл при этом не трогает.
    static func live(databaseURL: URL = databaseURL, bundle: Bundle = .main) throws -> Dependencies
    {
        try FileManager.default.createDirectory(
            at: databaseURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Единственное место, где приложение спрашивает время и пояс у телефона.
        let now: @Sendable () -> Date = { Date() }
        let timeZone: @Sendable () -> TimeZone = { .autoupdatingCurrent }

        let store = LocalDiaryStore(
            container: try DiaryDatabase.open(at: databaseURL), now: now, timeZone: timeZone)
        let info = AppInfo(infoDictionary: bundle.infoDictionary ?? [:])
        let secrets = KeychainStore(service: bundle.bundleIdentifier ?? "kbju")
        let settings = AppSettings(.standard)
        let log = Logger(subsystem: bundle.bundleIdentifier ?? "kbju", category: "journal")
        let vision: (GeminiModel) -> GeminiVision = { model in
            GeminiVision(
                secrets: secrets, model: model, now: now,
                journal: { record in
                    do {
                        try await store.add(record)
                    } catch {
                        // Счётчик собьётся, но распознанная еда важнее.
                        log.error("Запрос не попал в журнал")
                    }
                })
        }

        let currentVision: () -> any FoodVision = { vision(settings.model) }

        return Dependencies(
            diary: store, history: store, journal: store,
            queue: PhotoQueue(
                store: store, folder: PhotoFolder(photosURL(nextTo: databaseURL)),
                vision: currentVision,
                frequentFoods: { (try? store.frequentFoods(limit: 15)) ?? [] },
                now: now, timeZone: timeZone),
            connection: Connection.changes,
            resolver: FoodResolver(
                memory: store,
                catalog: OpenFoodFacts(appVersion: info.version, contact: info.contact)),
            secrets: secrets, settings: settings,
            vision: currentVision,
            checkKey: { key, model async throws(VisionError) in
                try await vision(model).checkKey(key)
            },
            info: info, now: now, timeZone: timeZone)
    }
}
