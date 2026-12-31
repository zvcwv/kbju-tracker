# Архитектура

> **Версия 2, сейчас не делаем.** Серверная архитектура на FastAPI. Действующая архитектура: `docs/ARCHITECTURE.md`.
> К началу версии 2 на телефоне уже есть SwiftData, `DiaryStore`, `FoodVision` и `ProductCatalog`. Сервер подключается за ними, экраны не переписываются. Перед стартом сверь схему БД с моделями SwiftData.

```mermaid
flowchart LR
  subgraph iPhone
    UI[SwiftUI экраны] --> Store[Stores]
    Store --> Local[(SwiftData)]
    Store --> Sync[SyncEngine]
  end
  Sync -->|HTTPS + токен| API[FastAPI роутеры]
  subgraph Сервер
    API --> S[Сервисы]
    S --> R[Репозитории] --> DB[(PostgreSQL)]
    S --> V[VisionProvider]
    S --> F[FoodResolver]
  end
  V --> Claude[Claude API]
  F --> MFDS[База 식약처]
  F --> OFF[Open Food Facts]
  F --> Web[Claude + веб-поиск]
```

## Папки

```text
backend/
  app/
    api/v1/        роутеры: analyses, entries, days, months, goals, foods, weights
    core/          config, auth, errors, logging
    db/            session, models, repositories/
    schemas/       Pydantic: запросы и ответы
    services/      diary, analysis, nutrition, resolver, goal_advice
    providers/
      vision/      base.py (Protocol), claude.py, fake.py
      food/        base.py (Protocol), history.py, mfds.py, off.py, web.py
      storage/     base.py, local.py
  migrations/
  tests/           unit/, api/, fixtures/, eval/
ios/
  project.yml
  App/             вход, навигация, DI
  Core/            APIClient, SyncEngine, модели SwiftData, Keychain
  DesignSystem/    Theme, Motion, ProgressRing, KineticText
  Features/        Today, AddFood, Confirm, Month, Settings
  Tests/
```

## Главные решения

| № | Решение | Почему |
|---|---|---|
| 1 | Анализ и запись разделены | ИИ ошибается. В дневник идёт только подтверждённое. |
| 2 | В записи лежит копия КБЖУ | Поправил продукт в базе, а прошлые дни не изменились |
| 3 | UUID записи создаёт телефон | Повторная отправка не создаёт дубль |
| 4 | Ккал считает сервер, а не ИИ | Модель даёт блюдо и граммы, арифметику делает код |
| 5 | `user_id` во всех таблицах сразу | Сейчас один человек, потом не придётся переделывать БД |
| 6 | Один токен вместо регистрации | Для одного пользователя достаточно |
| 7 | Обычные запросы без очередей | Один пользователь. Celery и Redis тут лишние. |
| 8 | Сначала локально, потом сервер | На работе сеть или сервер могут быть недоступны |
| 9 | Цели хранятся с датой начала | История не пересчитывается по новой цели |

## Схема БД

```mermaid
erDiagram
  users ||--o{ goals : has
  users ||--o{ entries : logs
  users ||--o{ weights : tracks
  users ||--o{ analyses : runs
  foods ||--o{ entries : used_in
  foods ||--o{ food_aliases : known_as
  analyses ||--o{ entries : produced
  analyses ||--o{ corrections : fixed_by
```

| Таблица | Поля |
|---|---|
| `users` | id, timezone (`Asia/Seoul`), created_at |
| `goals` | id, user_id, kcal, protein_g, carbs_g, fat_g, valid_from. UNIQUE(user_id, valid_from) |
| `foods` | id, user_id NULL, name, name_ko, barcode, basis (`g`/`ml`), kcal_100, protein_100, carbs_100, fat_100, source, source_ref, verified |
| `food_aliases` | id, user_id, alias, food_id, default_grams, uses. UNIQUE(user_id, alias) |
| `entries` | id (UUID от клиента), user_id, food_id NULL, analysis_id NULL, name, grams, kcal, protein_g, carbs_g, fat_g, source, origin, meal, eaten_at, local_date, updated_at, deleted_at |
| `analyses` | id, user_id, kind, image_path, model, prompt_version, result JSONB, status, input_tokens, output_tokens, latency_ms, created_at |
| `corrections` | id, analysis_id, item_index, predicted JSONB, final JSONB, created_at |
| `weights` | id, user_id, local_date, kg. UNIQUE(user_id, local_date) |

- `source`: `label`, `mfds`, `off`, `web`, `ai_estimate`, `manual`
- `origin`: `photo`, `label`, `barcode`, `text`, `recent`, `manual`
- `meal`: `breakfast`, `lunch`, `dinner`, `snack`
- Индекс: `entries(user_id, local_date) WHERE deleted_at IS NULL`
- `local_date` считает сервер из `eaten_at` и часового пояса пользователя. В тестах обязательны 23:59 и 00:01 по Сеулу.
- CHECK: `grams > 0`, КБЖУ `>= 0`

## Синхронизация

1. Запись сначала сохраняется в SwiftData со статусом `pending`, кольца обновляются сразу.
2. `SyncEngine` шлёт пачку `PUT /v1/entries/{id}`, при успехе ставит `synced`.
3. Ошибка сети: повтор через 2, 8, 30 секунд, потом при следующем открытии.
4. Конфликт: побеждает более поздний `updated_at`.
5. Удаление мягкое (`deleted_at`), поэтому тоже синхронизируется и отменяется.
6. Фото без сети ждёт в очереди и показывает «Распознаю, когда появится связь».

## Где живёт сервер

| Этап | Как | Минус |
|---|---|---|
| Старт | Docker Compose на Mac, доступ с iPhone через Tailscale | Mac должен быть включён |
| Потом | Тот же контейнер на VPS или PaaS | Небольшая плата в месяц |

Код одинаковый, меняются только переменные окружения.

## Безопасность

- Ключ Anthropic только в `backend/.env`
- Токен приложения в Keychain, сравнение через `secrets.compare_digest`
- Из фото удаляются EXIF и геометка до отправки
- Проверка загрузки: JPEG/PNG/HEIC, до 8 МБ, реальный тип по содержимому
- В логах нет фото, токенов и текста еды
- Дневной потолок вызовов ИИ: `AI_DAILY_LIMIT=60`, дальше ответ 429

## Куда расти

| Захотел | Что меняется |
|---|---|
| Другую модель зрения | Новый класс в `providers/vision` |
| Новую базу еды | Новый класс в `providers/food` |
| Свою модель | Датасет уже копится в `corrections` |
| Друзей и App Store | Вход через Apple, `user_id` уже везде |
| Фото в облаке | Новый класс в `providers/storage` |
| Виджет и Apple Health | iOS-модуль, сервер не трогаем |
