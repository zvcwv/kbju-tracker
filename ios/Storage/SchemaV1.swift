import Foundation
import SwiftData

/// Первая версия базы.
///
/// Как только приложение с дневником встало на iPhone, этот файл не меняется: для правок
/// заводится `SchemaV2` и шаг в `DiaryMigrationPlan`. Иначе старая база не откроется.
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            Entry.self, Goal.self, Food.self, FoodAlias.self, Weight.self,
            AnalysisLog.self, Correction.self, PendingPhoto.self,
        ]
    }

    /// Запись дневника. КБЖУ тут копия: правка продукта не меняет прошлые дни.
    @Model
    final class Entry {
        #Index<Entry>([\.dayKey], [\.eatenAt])

        @Attribute(.unique) var id: UUID
        var name: String
        var nameKo: String?
        var grams: Decimal
        var unit: String
        var kcal100: Decimal
        var protein100: Decimal
        var carbs100: Decimal
        var fat100: Decimal
        var kcal: Decimal
        var proteinG: Decimal
        var carbsG: Decimal
        var fatG: Decimal
        var source: String
        var sourceRef: String?
        var origin: String
        var meal: String
        var eatenAt: Date
        var dayKey: String
        var foodID: UUID?
        var analysisID: UUID?
        var createdAt: Date
        var updatedAt: Date
        var deletedAt: Date?

        init(
            id: UUID, name: String, nameKo: String?, grams: Decimal, unit: String,
            kcal100: Decimal, protein100: Decimal, carbs100: Decimal, fat100: Decimal,
            kcal: Decimal, proteinG: Decimal, carbsG: Decimal, fatG: Decimal,
            source: String, sourceRef: String?, origin: String, meal: String,
            eatenAt: Date, dayKey: String, foodID: UUID?, analysisID: UUID?,
            createdAt: Date, updatedAt: Date, deletedAt: Date?
        ) {
            self.id = id
            self.name = name
            self.nameKo = nameKo
            self.grams = grams
            self.unit = unit
            self.kcal100 = kcal100
            self.protein100 = protein100
            self.carbs100 = carbs100
            self.fat100 = fat100
            self.kcal = kcal
            self.proteinG = proteinG
            self.carbsG = carbsG
            self.fatG = fatG
            self.source = source
            self.sourceRef = sourceRef
            self.origin = origin
            self.meal = meal
            self.eatenAt = eatenAt
            self.dayKey = dayKey
            self.foodID = foodID
            self.analysisID = analysisID
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.deletedAt = deletedAt
        }
    }

    /// Цель на день. Действует с `validFrom` до следующей цели.
    @Model
    final class Goal {
        var id: UUID
        var kcal: Decimal
        var proteinG: Decimal
        var carbsG: Decimal
        var fatG: Decimal
        @Attribute(.unique) var validFrom: String
        var updatedAt: Date

        init(
            id: UUID, kcal: Decimal, proteinG: Decimal, carbsG: Decimal, fatG: Decimal,
            validFrom: String, updatedAt: Date
        ) {
            self.id = id
            self.kcal = kcal
            self.proteinG = proteinG
            self.carbsG = carbsG
            self.fatG = fatG
            self.validFrom = validFrom
            self.updatedAt = updatedAt
        }
    }

    @Model
    final class Food {
        #Index<Food>([\.barcode])

        @Attribute(.unique) var id: UUID
        var name: String
        var nameKo: String?
        var barcode: String?
        var basis: String
        var kcal100: Decimal
        var protein100: Decimal
        var carbs100: Decimal
        var fat100: Decimal
        var packageAmount: Decimal?
        var source: String
        var sourceRef: String?
        var updatedAt: Date

        init(
            id: UUID, name: String, nameKo: String?, barcode: String?, basis: String,
            kcal100: Decimal, protein100: Decimal, carbs100: Decimal, fat100: Decimal,
            packageAmount: Decimal?, source: String, sourceRef: String?, updatedAt: Date
        ) {
            self.id = id
            self.name = name
            self.nameKo = nameKo
            self.barcode = barcode
            self.basis = basis
            self.kcal100 = kcal100
            self.protein100 = protein100
            self.carbs100 = carbs100
            self.fat100 = fat100
            self.packageAmount = packageAmount
            self.source = source
            self.sourceRef = sourceRef
            self.updatedAt = updatedAt
        }
    }

    /// Как пользователь называет продукт и сколько обычно ест.
    @Model
    final class FoodAlias {
        var id: UUID
        @Attribute(.unique) var alias: String
        var foodID: UUID
        var defaultGrams: Decimal
        var recentGrams: [Decimal]
        var uses: Int
        var lastUsedAt: Date
        var updatedAt: Date

        init(
            id: UUID, alias: String, foodID: UUID, defaultGrams: Decimal, recentGrams: [Decimal],
            uses: Int, lastUsedAt: Date, updatedAt: Date
        ) {
            self.id = id
            self.alias = alias
            self.foodID = foodID
            self.defaultGrams = defaultGrams
            self.recentGrams = recentGrams
            self.uses = uses
            self.lastUsedAt = lastUsedAt
            self.updatedAt = updatedAt
        }
    }

    @Model
    final class Weight {
        var id: UUID
        @Attribute(.unique) var dayKey: String
        var kg: Decimal
        var updatedAt: Date

        init(id: UUID, dayKey: String, kg: Decimal, updatedAt: Date) {
            self.id = id
            self.dayKey = dayKey
            self.kg = kg
            self.updatedAt = updatedAt
        }
    }

    /// Журнал запросов к модели. Текста еды, фото и ключа тут нет.
    @Model
    final class AnalysisLog {
        #Index<AnalysisLog>([\.createdAt])

        @Attribute(.unique) var id: UUID
        var kind: String
        var model: String
        var promptVersion: String
        var status: String
        var inputTokens: Int?
        var outputTokens: Int?
        var latencyMs: Int
        var createdAt: Date

        init(
            id: UUID, kind: String, model: String, promptVersion: String, status: String,
            inputTokens: Int?, outputTokens: Int?, latencyMs: Int, createdAt: Date
        ) {
            self.id = id
            self.kind = kind
            self.model = model
            self.promptVersion = promptVersion
            self.status = status
            self.inputTokens = inputTokens
            self.outputTokens = outputTokens
            self.latencyMs = latencyMs
            self.createdAt = createdAt
        }
    }

    /// Что предсказала модель и что оставил пользователь.
    @Model
    final class Correction {
        @Attribute(.unique) var id: UUID
        var analysisID: UUID
        var itemIndex: Int
        var predictedJSON: String
        var finalJSON: String
        var createdAt: Date

        init(
            id: UUID, analysisID: UUID, itemIndex: Int, predictedJSON: String, finalJSON: String,
            createdAt: Date
        ) {
            self.id = id
            self.analysisID = analysisID
            self.itemIndex = itemIndex
            self.predictedJSON = predictedJSON
            self.finalJSON = finalJSON
            self.createdAt = createdAt
        }
    }

    /// Снимок, который ждёт связи. Сам файл лежит в папке приложения.
    @Model
    final class PendingPhoto {
        @Attribute(.unique) var id: UUID
        var kind: String
        var fileName: String
        var totalGrams: Decimal?
        var createdAt: Date

        init(id: UUID, kind: String, fileName: String, totalGrams: Decimal?, createdAt: Date) {
            self.id = id
            self.kind = kind
            self.fileName = fileName
            self.totalGrams = totalGrams
            self.createdAt = createdAt
        }
    }
}
