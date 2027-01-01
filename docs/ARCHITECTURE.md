# Архитектура

Версия 1 работает целиком на iPhone. Своего сервера нет, дневник лежит в SwiftData. Наружу приложение ходит только в Gemini API и Open Food Facts. Серверная версия отложена, её документы в `docs/v2/`.

```mermaid
flowchart LR
  subgraph iPhone
    UI[SwiftUI экраны] --> Store[Stores]
    Store --> D[DiaryStore] --> Local[(SwiftData)]
    Store --> R[FoodResolver]
    R --> Local
    Store --> V[FoodVision]
    R --> C[ProductCatalog]
    Store --> B[Backup JSON]
    Store --> Q[PhotoQueue]
    Q --> Local
    Q --> V
    B --> Local
    K[Keychain] --> V
  end
  V -->|HTTPS + ключ пользователя| Gemini[Gemini API]
  C -->|HTTPS| OFF[Open Food Facts]
  B <--> Files[Файлы / iCloud Drive]
```

## Папки

```text
Makefile                     project, check, ios-check, ui-check
scripts/pick-simulator.py    выбирает симулятор для ios-check
ios/
  project.yml                XcodeGen, .xcodeproj в git не лежит
  Config/
    Base.xcconfig            в git, подключает Local.xcconfig, если он есть
    Local.example.xcconfig   в git, образец
    Info.plist               только контакт для OFF, остальное добавляет Xcode
    Local.xcconfig           НЕ в git: команда подписи, bundle id, контакт для OFF
  App/                       вход, вкладки, Dependencies, Demo (поддельная сборка)
  Storage/                   модели SwiftData, LocalDiaryStore, миграции
  DesignSystem/              Theme, Motion, ProgressRing, KineticText, поля и полоски
  Features/                  Today (и прошлые дни), AddFood (с подтверждением), Month (календарь и вес), Settings
  Tests/                     тесты приложения и хранилища, идут в симуляторе
  UITests/
  Packages/KBJUCore/         логика без UI, тесты идут на Mac за секунды
    Sources/KBJUCore/
      Domain/                Nutrition, DayKey, FoodForm (поля формы), GoalAdvice
      Vision/                FoodVision, FakeVision, GeminiVision, схемы, ошибки
      Catalog/               ProductCatalog, OpenFoodFacts, FakeCatalog
      Resolver/              FoodResolver, FoodMemory, MealDraft (экран подтверждения)
      Backup/                формат файла, чтение, проверка, слияние
      Queue/                 PhotoQueue, PendingPhoto, PhotoFolder
      Secrets/               SecretStore, KeychainStore, InMemorySecretStore
    Sources/kbju-eval/       программа для make eval
    Tests/KBJUCoreTests/     тесты и Fixtures/ с записанными ответами
```

`KBJUCore` не импортирует SwiftUI и SwiftData. Поэтому `make check` не запускает симулятор.

## Протоколы

Через них в версии 2 подключится сервер. Экраны знают только протоколы.

```swift
protocol FoodVision: Sendable {
    func analyzePhoto(_ image: PreparedImage, frequentFoods: [String]) async throws(VisionError) -> Analysis<PhotoResult>
    func readLabel(_ image: PreparedImage) async throws(VisionError) -> Analysis<LabelResult>
    func parseText(_ text: String, frequentFoods: [String]) async throws(VisionError) -> Analysis<TextResult>
}

protocol ProductCatalog: Sendable {
    /// found, noNutrition (товар есть, КБЖУ нет) или notFound. Ошибка: база недоступна.
    /// Это разные случаи для пользователя.
    func product(barcode: Barcode) async throws(CatalogError) -> CatalogAnswer
}

@MainActor
protocol DiaryStore {
    func save(_ draft: EntryDraft) throws             // правка записи и КБЖУ в памяти
    /// «Записать»: записи, память, исправления. `pending`: снимок, который уходит из очереди.
    func confirm(_ foods: [ConfirmedFood], pending: UUID?) throws
    func delete(_ id: UUID) throws
    func restore(_ id: UUID) throws
    func day(_ key: DayKey) throws -> DaySummary
    func hasEntries() throws -> Bool
    func month(_ key: MonthKey) throws -> MonthSummary
    func setGoal(_ target: Nutrition) throws          // действует с сегодняшнего дня
    func setWeight(_ kg: Decimal, on day: DayKey) throws
    func weights(from: DayKey, to: DayKey) throws -> [WeightRecord]
    func goalAdvice() throws -> GoalAdvice
    func makeBackup(appVersion: String) throws -> Backup
    func previewImport(_ backup: Backup) throws -> BackupMerge
    func importBackup(_ backup: Backup) throws -> BackupMerge
    func exportCSV() throws -> String
}
```

`LocalDiaryStore` отвечает ещё за четыре протокола: `PendingPhotoStore` (снимки в очереди), `FoodMemory` (что уже знаем о блюде или штрихкоде), `FoodHistory` (недавнее, частое, поиск) и `AnalysisJournal` (запросы к модели). База одна, а экрану и `FoodResolver` видно только нужное.

Наружу `DiaryStore` отдаёт простые структуры (`EntryRecord`, `GoalRecord` и другие), а не объекты SwiftData. Те же структуры лежат в бэкапе. Правила записи (проверки, `dayKey`, время правки) живут в `EntryRecord` внутри `KBJUCore`, поэтому тестируются без симулятора.

`Dependencies` собирает всё это один раз при запуске: `live()` настоящие части, `Demo` поддельные (база в памяти, часы стоят, сети нет). Поддельную сборку включает аргумент `--demo=day`, в Release её нет. Другие значения: `full`, `empty`, `month` (60 дней еды и веса), `limit`, `nokey`, `label`, `broken`. На ней идут превью, UI-тесты и скриншоты.

Дневник лежит в `Application Support/Diary/diary.store`. Адрес не меняется: по новому приложение увидит пустой дневник.

| Протокол | Версия 1 | Для тестов и превью | Версия 2 |
|---|---|---|---|
| `FoodVision` | `GeminiVision` | `FakeVision` | `BackendVision` → FastAPI |
| `ProductCatalog` | `OpenFoodFacts` | `FakeCatalog` | `BackendCatalog` → FastAPI |
| `DiaryStore` | `LocalDiaryStore` (SwiftData) | он же, база в памяти | он же плюс `SyncEngine` |
| `SecretStore` | `KeychainStore` | `InMemorySecretStore` | хранит ещё и токен сервера |

Сигнатуры могут уточниться при реализации. Не меняется правило: **экран не знает, кто за протоколом**, а все изменения дневника идут через `DiaryStore`, чтобы `updatedAt`, `dayKey` и мягкое удаление ставились в одном месте.

## Главные решения

| № | Решение | Почему |
|---|---|---|
| 1 | Сначала без сервера | Бесплатно, Mac не должен быть включён, дневник работает без сети |
| 2 | Анализ и запись разделены | ИИ ошибается. В дневник идёт только подтверждённое. |
| 3 | В записи лежит копия КБЖУ | Поправил продукт, а прошлые дни не изменились |
| 4 | Ккал считает код, а не ИИ | Модель даёт блюдо и граммы, арифметику делает `Nutrition` |
| 5 | UUID создаёт телефон, у записей есть `updatedAt` и `deletedAt` | Нужно для импорта без дублей сейчас и для синхронизации потом |
| 6 | Ключ Gemini вводит пользователь, он лежит в Keychain | Ключ в коде можно достать из приложения и из git |
| 7 | Обычный REST через `URLSession`, без SDK | Два запроса не стоят зависимости |
| 8 | Цели хранятся с датой начала | История не пересчитывается по новой цели |
| 9 | День записи сохраняется, а не вычисляется | Сменил часовой пояс, а прошлые дни остались на месте |
| 10 | JSON-бэкап в версии 1 | Данные живут на одном телефоне, другой копии нет |

## Модели SwiftData

| Модель | Поля |
|---|---|
| `Entry` | id (UUID, unique), name, nameKo?, grams, unit (`g`/`ml`), kcal100, protein100, carbs100, fat100, kcal, proteinG, carbsG, fatG, source, sourceRef?, origin, meal, eatenAt, dayKey, foodID?, analysisID?, createdAt, updatedAt, deletedAt? |
| `Goal` | id, kcal, proteinG, carbsG, fatG, validFrom (dayKey, unique), updatedAt |
| `Food` | id, name, nameKo?, barcode?, basis (`g`/`ml`), kcal100, protein100, carbs100, fat100, packageAmount?, source, sourceRef?, updatedAt |
| `FoodAlias` | id, alias (нормализованный, unique), foodID, defaultGrams, recentGrams (до 5), uses, lastUsedAt, updatedAt |
| `Weight` | id, dayKey (unique), kg, updatedAt |
| `AnalysisLog` | id, kind, model, promptVersion, status, inputTokens?, outputTokens?, latencyMs, createdAt |
| `Correction` | id, analysisID, itemIndex, predictedJSON, finalJSON, createdAt |
| `PendingPhoto` | id, kind, fileName, totalGrams?, createdAt |

- `source`: `label`, `off`, `ai_estimate`, `manual`. В версии 2 добавятся `mfds` и `web`, поэтому незнакомое значение при чтении не роняет приложение.
- `origin`: `photo`, `label`, `barcode`, `text`, `recent`, `manual`
- `meal`: `breakfast`, `lunch`, `dinner`, `snack`
- Все граммы, ккал и КБЖУ: `Decimal`. Дробные константы создавай из строки: `Decimal(string: "2.7")`, потому что литерал `2.7` проходит через `Double`.
- Проверки `grams > 0` и КБЖУ `>= 0` делает `DiaryStore`: в SwiftData нет CHECK.
- Числа округляются до сотых, время до миллисекунд. Тогда база и JSON возвращают ровно то, что записали.

### День записи

`dayKey` это строка `YYYY-MM-DD`. Она считается один раз, при сохранении, из `eatenAt` и часового пояса телефона. Пользователь поменял время записи: `dayKey` пересчитывается. Поменял только граммы или название: день остаётся, даже если телефон уже в другом поясе. Часовой пояс и «сейчас» передаются в код параметрами, а не берутся внутри. В тестах обязательны 23:59 и 00:01 по Сеулу.

### Миграции

Единственная копия дневника лежит на телефоне, поэтому схема с первого дня версионная: `VersionedSchema` и `SchemaMigrationPlan`. Как только приложение с дневником встало на iPhone, `SchemaV1` не меняется: для правок заводится `SchemaV2` и тест миграции на базе от старой версии. База не открылась: показать ошибку и предложить экспорт, **никогда не удалять файл базы молча**.

## Бэкап в JSON

- Файл `kbju-backup-YYYY-MM-DD.json`, сохраняется через системное окно «Файлы».
- Внутри: `format` = `kbju-backup`, `formatVersion` = 1, `exportedAt`, `appVersion` и массивы `entries` (вместе с удалёнными), `goals`, `foods`, `aliases`, `weights`, `corrections`.
- **Ключа Gemini, фото и журнала `AnalysisLog` в файле нет.**
- Даты в ISO 8601 с поясом, UUID строками, числа без потери точности: тест «экспорт → импорт → экспорт» даёт те же данные.

Импорт:

1. Прочитать и проверить весь файл до первой записи в базу. Ошибка: ничего не изменилось, показать причину.
2. `formatVersion` новее известной: отказ с текстом «Файл из более новой версии приложения».
3. Показать, сколько записей добавится, обновится и останется как есть. Ждать подтверждения.
4. Слить по `id`: побеждает более поздний `updatedAt`. Для `Goal`, `Weight` и `FoodAlias` ключ это `validFrom`, `dayKey` и `alias`. Повторный импорт того же файла ничего не меняет.
5. Сохранить одной операцией. Сбой: откатить всё.

Импорт в пустое приложение это восстановление. Режима «удалить всё и заменить» нет. Последний экспорт старше 7 дней: спокойная строка-напоминание в настройках.

## Без сети и без лимита

| Действие | Нет сети | Лимит Gemini кончился |
|---|---|---|
| Дневник, месяц, вес, цели, бэкап | Работает | Работает |
| Недавнее и ручной ввод | Работает | Работает |
| Штрихкод | Только товары, которые уже сканировали | Работает |
| Фото, этикетка | Снимок ждёт в очереди | Понятная ошибка, ручной ввод |
| Текст | Поиск по своей истории, ручной ввод | То же самое |

Каждую строку проверяет `ios/Tests/OfflineTests.swift`.

### Очередь фото

Нет связи: рядом с ошибкой кнопка «Распознать, когда появится связь». Снимок ложится в очередь, на «Сегодня» появляется карточка «Снимки в очереди».

- Строка `PendingPhoto` лежит в базе, рядом с базой папка `Photos`: снимок `<id>.jpg` и ответ `<id>.json`. Поэтому перезапуск не теряет ни снимок, ни уже полученный ответ.
- `PhotoQueue` распознаёт по одному снимку, когда появилась связь или открыли приложение. В дневник сама не пишет: ответ ждёт проверки.
- Связи снова нет: снимок ждёт дальше, остальные не отправляются.
- Лимит кончился: вся очередь молчит до времени обновления, потом продолжает сама.
- Другая ошибка: этот снимок стоит с причиной. Из него можно попробовать ещё раз, вписать еду вручную или удалить его.
- «Записать» сохраняет еду и убирает снимок одной операцией базы. Еда попадает в тот день и время, когда её сняли.
- В фоне, пока приложение закрыто, очередь не работает.
- Штрихкод, с которым пришли к этикетке, в очереди не хранится: в `SchemaV1` для него нет поля. Товар запомнится по названию.

## Безопасность и приватность

- Ключ Gemini: только Keychain, `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`. Не в `UserDefaults`, не в SwiftData, не в бэкапе, не в логах, не в git.
- Ключ уходит в заголовке `x-goog-api-key` и только на `generativelanguage.googleapis.com`. В адресе запроса его нет.
- Ключ в приложении допустим, потому что это личная сборка и свой ключ. Google не советует держать ключи в клиенте для публичных приложений. Перед App Store нужен сервер из версии 2.
- **На бесплатном тарифе Google использует запросы и ответы для улучшения своих продуктов, их могут читать люди.** Приложение говорит об этом до первого ввода ключа. Вес, цели и дневник в Gemini не уходят, только снимок или текст еды и названия частых блюд.
- Перед отправкой снимок пережимается, EXIF и геометка удаляются.
- В логах нет фото, ключа и текста еды.

## Переход на версию 2

| Захотел | Что меняется |
|---|---|
| Свой сервер | `BackendVision`, `BackendCatalog` и `SyncEngine`. Экраны не меняются. |
| Перенести дневник | Сервер принимает JSON-бэкап версии 1 |
| Другую модель зрения | Новый класс, который реализует `FoodVision` |
| Свою модель | Датасет уже копится в `Correction` |
| Друзей и App Store | Сервер, вход через Apple, ключ ИИ только на сервере |

Схема БД, контракт API и правила синхронизации: `docs/v2/`.
