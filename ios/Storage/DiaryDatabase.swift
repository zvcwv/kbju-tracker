import Foundation
import SwiftData

/// Все версии базы по порядку. Новая версия: добавь схему в `schemas` и шаг в `stages`.
enum DiaryMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

enum DiaryDatabase {
    /// Открывает базу по адресу файла. Не открылась: бросает ошибку и НЕ трогает файл,
    /// потому что другой копии дневника может не быть.
    static func open(at url: URL) throws -> ModelContainer {
        try container(ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
    }

    /// База в памяти: для тестов и превью.
    static func inMemory() throws -> ModelContainer {
        try container(
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    private static var schema: Schema { Schema(versionedSchema: SchemaV1.self) }

    private static func container(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: schema, migrationPlan: DiaryMigrationPlan.self, configurations: configuration)
    }
}
