# Распознавание еды

## Принцип

Модель отвечает на вопросы «что это» и «сколько примерно граммов». КБЖУ берём из этикетки, своей истории или Open Food Facts. Оценка модели идёт в ход, только когда ничего не нашлось, и помечается `ai_estimate`.

**Свою модель в v1 не обучаем.** Приложение запоминает исправления (раздел «Память»). Они же станут датасетом, если понадобится своя модель.

Всё ниже про Gemini и Open Food Facts сверено с документацией 01.01.2027. Модели меняются быстро: перед реализацией открой ссылки ещё раз.

## Gemini: модель

| | |
|---|---|
| Модель по умолчанию | `gemini-3.6-flash` |
| Можно выбрать в настройках | `gemini-3.8-flash`, `gemini-3.5-flash-lite` |
| Бесплатный тариф | Есть у всех трёх: вход и выход бесплатны |
| Поиск Google в запросе | На бесплатном тарифе недоступен |

**Почему не `gemini-3.5-flash`.** Google объявил её устаревшей, запросы к ней уже автоматически уходят в `gemini-3.6-flash`. Указываем ту модель, которая отвечает на самом деле. [Страница модели](https://ai.google.dev/gemini-api/docs/models/gemini-3.5-flash), [список устаревших](https://ai.google.dev/gemini-api/docs/deprecations).

Имя модели лежит в одном месте кода и пишется в `AnalysisLog`.

## Gemini: лимиты

- **Точных чисел бесплатного тарифа для Flash в документации нет.** Google отправляет смотреть их в [AI Studio](https://aistudio.google.com/rate-limit). Число запросов в день пользователь смотрит там для своего проекта. В код и тексты интерфейса число не зашивать.
- Лимиты трёх видов: запросы в минуту, токены в минуту, запросы в день. Считаются на проект, а не на ключ: новый ключ в том же проекте лимит не вернёт.
- Дневной лимит обнуляется в полночь по тихоокеанскому времени: в Сеуле это 17:00 зимой и 16:00 летом. Считай через `America/Los_Angeles`, не через сдвиг в часах.
- Google не гарантирует указанные лимиты.
- В настройках показываем «Запросов сегодня: N» из `AnalysisLog`. День тут тоже тихоокеанский.

## Gemini: ключ

1. Пользователь создаёт ключ в [AI Studio](https://aistudio.google.com/apikey) и вставляет его в настройках приложения.
2. Поле скрытое (`SecureField`). После сохранения видны только последние 4 символа, есть кнопки «Проверить» и «Удалить».
3. «Проверить» запрашивает описание модели (`GET /v1beta/models/{model}`), а не распознавание. Тратит ли это лимит, в документации не сказано.
4. Новый ключ может заработать не сразу: до минуты приходит 401. Текст ошибки об этом говорит.
5. Google может попросить [подтвердить проект](https://ai.google.dev/gemini-api/docs/verification) с телефона: до этого приходит 403.

## Gemini: запрос

Используем Interactions API: Google рекомендует его для новых проектов, `generateContent` назван устаревшим, хотя и поддерживается. [Обзор](https://ai.google.dev/gemini-api/docs/interactions), [структурный ответ](https://ai.google.dev/gemini-api/docs/structured-output).

```http
POST https://generativelanguage.googleapis.com/v1beta/interactions
x-goog-api-key: <ключ из Keychain>
Content-Type: application/json
Api-Revision: 2026-05-20
```

```json
{
  "model": "gemini-3.6-flash",
  "store": false,
  "system_instruction": "Правила распознавания",
  "input": [
    {"type": "text", "text": "Частые блюда пользователя: ..."},
    {"type": "image", "mime_type": "image/jpeg", "data": "<base64>"}
  ],
  "generation_config": {"thinking_level": "low"},
  "response_format": {
    "type": "text",
    "mime_type": "application/json",
    "schema": {"type": "object", "properties": {}, "required": []}
  }
}
```

- `store: false` обязателен. По умолчанию Google хранит запросы, на бесплатном тарифе 1 день.
- `temperature`, `top_p`, `top_k` не отправляем: новые модели их игнорируют или отвечают 400.
- `thinking_level`: `low` для этикетки и текста, для фото порции `medium`. Уровень `minimal` у `gemini-3.8-flash` не поддерживается.
- Поле может быть пустым: `"type": ["number", "null"]`. Все поля перечисляем в `required`.
- Схема следит за формой, а не за смыслом. Диапазоны чисел и длину строк проверяем сами.
- Запрос целиком не больше 20 МБ. Снимок 1280 px в JPEG укладывается с большим запасом.
- Таймаут 40 секунд.

## Gemini: ответ

```json
{
  "status": "completed",
  "steps": [
    {"type": "model_output", "content": [{"type": "text", "text": "{\"is_food\": true, \"items\": []}"}]}
  ],
  "usage": {"total_input_tokens": 1500, "total_output_tokens": 300, "total_thought_tokens": 200}
}
```

Числа условные. Берём текст из последнего шага `model_output`, остальные шаги пропускаем. `status` не `completed` (`incomplete`, `failed`, `requires_continuation`): это ошибка, обрезанный JSON не разбираем. Причина отказа может прийти с кодом 200 в массиве `errors`: берём `errors[0].code`.

## Ошибки

Формат: `{"error": {"code": "...", "message": "..."}}`. [Полный список](https://ai.google.dev/gemini-api/docs/api-errors).

| Что пришло | `VisionError` | Текст для пользователя | Повтор |
|---|---|---|---|
| Ключа нет в Keychain | `noKey` | «Добавь ключ Gemini в настройках» | Нет |
| 401 `authentication` | `badKey` | «Ключ не подошёл. Новый ключ может заработать через минуту.» | Нет |
| 403 `permission_denied`, 402 `payment_required`, 400 `failed_precondition` | `accessDenied` | «Google не пускает этот проект. Проверь его в AI Studio.» | Нет |
| 429 `quota_exceeded` | `dailyLimit` | «Бесплатный лимит на сегодня кончился. Обновится в 17:00.» | Нет |
| 429 `rate_limit_exceeded`, `too_many_requests` | `tooFast` | «Слишком много запросов подряд. Подожди минуту.» | Кнопкой |
| 429 с другим кодом | `limit` | «Лимит Gemini кончился. Попробуй позже.» | Кнопкой |
| 500, 503, 504 | `unavailable` | «Gemini не отвечает. Попробуй ещё раз.» | 1 раз сам, через 2 секунды |
| 404 `model_not_found` | `modelGone` | «Этой модели больше нет. Выбери другую в настройках.» | Нет |
| `safety`, `content_blocked` и похожие | `blocked` | «Модель отказалась разбирать снимок» | Нет |
| Нет сети, таймаут | `offline`, `timeout` | «Нет связи с Gemini» | Очередь |
| Не тот JSON, `incomplete`, остальные коды | `badResponse` | «Не удалось разобрать ответ» | Кнопкой |

- **На каждой ошибке есть кнопка «Ввести вручную».** Введённый текст, граммы и снимок не пропадают.
- Время обновления лимита считает код в часовом поясе телефона. «17:00» в таблице это пример.
- `message` от Google пользователю не показываем и в лог не пишем.
- Переадресацию не выполняем: `URLSession` перенёс бы на новый адрес заголовок с ключом.
- Каждая попытка, в том числе повтор, это отдельная строка `AnalysisLog`. Нет связи: строки нет, запрос до Google не дошёл.
- Поля и коды выше взяты из документации, живым запросом не проверены. Первый настоящий ответ сохрани в `Fixtures/` (без ключа) и сверь.

## Схемы

Поля в JSON в `snake_case`, в Swift обычный `camelCase`: их переводит `JSONDecoder` внутри `GeminiVision`. Методы `FoodVision` возвращают `Analysis<...>`: результат и номер анализа, по которому запись и исправление связаны с `AnalysisLog`.

```swift
struct Per100: Codable, Sendable, Equatable {
    var kcal: Decimal
    var proteinG: Decimal
    var carbsG: Decimal
    var fatG: Decimal
}

enum Confidence: String, Codable, Sendable { case high, medium, low }

struct PhotoItem: Codable, Sendable, Equatable {
    var nameRu: String
    var nameKo: String?
    var nameEn: String
    var grams: Decimal
    var gramsLow: Decimal
    var gramsHigh: Decimal
    var confidence: Confidence
    var fallbackPer100: Per100
}

struct PhotoResult: Codable, Sendable, Equatable {
    var isFood: Bool
    var items: [PhotoItem]
}

enum LabelBasis: String, Codable, Sendable {
    case per100 = "per_100", perServing = "per_serving", perPackage = "per_package", unclear
}

enum AmountUnit: String, Codable, Sendable { case g, ml }

struct LabelResult: Codable, Sendable, Equatable {
    var readable: Bool
    var productName: String?
    var basis: LabelBasis
    var unit: AmountUnit
    var basisAmount: Decimal?
    var packageAmount: Decimal?
    var kcal: Decimal?
    var proteinG: Decimal?
    var carbsG: Decimal?
    var fatG: Decimal?
}

struct TextItem: Codable, Sendable, Equatable {
    var original: String
    var nameRu: String
    var nameKo: String?
    var nameEn: String
    var grams: Decimal
    var gramsGuessed: Bool
    var fallbackPer100: Per100
}

struct TextResult: Codable, Sendable, Equatable {
    var items: [TextItem]
}
```

Это результат `FoodVision`, а не формат Gemini. Когда появится сервер, он вернёт то же самое.

## Фото порции

1. Телефон сжимает снимок до 1280 px по длинной стороне и убирает EXIF.
2. В запрос идёт до 15 названий частых блюд пользователя.
3. Модель возвращает блюда и диапазон граммов.
4. Есть вес с весов: код пропорционально подгоняет граммы блюд под эту сумму.
5. `FoodResolver` ищет КБЖУ, пользователь подтверждает.

По одному фото вес определяется примерно: не видно глубину миски, масло и соус. Поэтому показываем диапазон и быстрые кнопки −25 %, +25 %.

## Этикетка

Главная ловушка: на что указаны цифры. На корейских упаковках встречаются:

| Надпись | `basis` |
|---|---|
| `100g당`, `100ml당` | `per_100` |
| `1회 제공량당` | `per_serving`, нужен вес порции |
| `총 내용량 120g`, `1봉지당` | `per_package`, нужен вес упаковки |

- Пересчёт: `value / basisAmount * 100`.
- `basis = unclear` или нет веса: спросить пользователя, не угадывать.
- `% 영양성분 기준치` это процент дневной нормы, не граммы.
- Поле не читается: `null`, а не догадка.

## Текст

«2 яйца, рис 200 г и 신라면» превращается в 3 продукта. Русский, корейский и английский можно мешать. Граммы не указаны: берём `defaultGrams` из истории, иначе обычную порцию с флагом `gramsGuessed`.

Пока пользователь печатает, снизу появляются совпадения из его истории. Это работает без сети и не тратит лимит.

## Ручной ввод

Название, граммы, КБЖУ на 100 г или на всю порцию. Ккал не указаны: посчитать по `4*белок + 4*углеводы + 9*жиры` и показать, что это расчёт. `source = manual`. Запись попадает в историю, в следующий раз она в «Недавнем».

## FoodResolver: порядок поиска

| Шаг | Источник | Условие успеха |
|---|---|---|
| 1 | История пользователя (`FoodAlias`) | Точное совпадение названия после нормализации |
| 2 | Open Food Facts | Только по штрихкоду. Заполнены ккал и белок. |
| 3 | `fallbackPer100` | Всегда, `source = ai_estimate` |

Найденное сохраняется в `Food`, второй раз наружу не ходим. База 식약처 и веб-поиск отложены до версии 2, поэтому в v1 домашняя еда чаще помечена «Примерно». Лекарство: поправить один раз, дальше сработает история.

## Open Food Facts

Приложение ходит туда напрямую, ключ не нужен. [Документация](https://openfoodfacts.github.io/openfoodfacts-server/api/).

```text
GET https://world.openfoodfacts.org/api/v3.6/product/{barcode}.json
    ?fields=code,product_name,product_name_ko,brands,quantity,product_quantity,product_quantity_unit,serving_quantity,nutrition
User-Agent: KBJUTracker/1.0 (контакт из Local.xcconfig)
```

Проверено живыми запросами:

- **В v3.6 поле `nutriments` приходит пустым.** КБЖУ лежит в `product.nutrition.aggregated_set.nutrients`: ключи `energy-kcal`, `proteins`, `carbohydrates`, `fat`, у каждого `value` и `unit`. Версия v2 с `nutriments` объявлена устаревшей.
- `aggregated_set.per` говорит, на что указаны цифры. Во всех проверенных ответах там `100g`. Другое значение: в расчёт не брать без понятного пересчёта, предложить фото этикетки.
- `preparation` должно быть `as_sold`. Для готового продукта цифры другие.
- `source` = `estimate` у нутриента означает расчёт по составу, а не этикетку: такой КБЖУ не берём.
- Товар найден: HTTP 200, `result.id` = `product_found`. Нет товара: HTTP 404 и `product_not_found`. Это не сбой, а подсказка «Сфотографируй этикетку».
- Корейские товары в базе есть: 신라면 `8801043014809` (421 ккал на 100 г) и 불닭볶음면 `8801073110502` (400 ккал). Название может быть только на английском. Полнота базы по Корее не измерена.

Лимиты и правила:

- 15 запросов товара в минуту с одного IP, иначе могут забанить. Раньше в плане стояло 100, это неверно.
- 503 означает общую перегрузку: одна повторная попытка кнопкой.
- Свой `User-Agent` с контактом обязателен. Контакт пользователь вписывает в `Local.xcconfig` сам.
- Найденный товар кэшируется в `Food`, повторный скан работает без сети.
- Данные вносят люди, возможны ошибки. Проверки ниже обязательны.
- Лицензия ODbL: в настройках строка «Данные о товарах: Open Food Facts» со ссылкой.

## Проверки

- Ккал сходятся: `4*белок + 4*углеводы + 9*жиры` отличается не больше чем на 20 %, иначе предупреждение `energy_mismatch`. Клетчатка и алкоголь дают честные расхождения, поэтому это не отказ.
- На 100 г: ккал 0–900, каждое из БЖУ 0–100, сумма БЖУ до 105.
- Порция 1–3000 г.
- Другие предупреждения: `grams_guessed`, `label_partly_unreadable`, `basis_unclear`.

## Память

1. Пользователь исправил блюдо или граммы: пишем в `Correction`.
2. Обновляем `FoodAlias`: название, продукт, обычная порция (медиана последних 5).
3. Следующий анализ получает эти блюда в подсказке.

## Оценка качества

`make eval` прогоняет `eval/cases.yaml` через настоящий Gemini. Запускает только пользователь: тратится дневной лимит. Ключ берётся из переменной окружения `GEMINI_API_KEY`, в файл не пишется. Между запросами пауза, при `dailyLimit` прогон останавливается и печатает, сколько успел.

Нужно 20+ своих фото: 10 тарелок, взвешенных на кухонных весах, и 10 этикеток. Фото лежат в `eval/photos/`, в git их нет.

| Метрика | Порог v1 |
|---|---|
| Поля этикетки верны | ≥ 95 % |
| Главное блюдо названо верно | ≥ 85 % |
| Средняя ошибка граммов | ≤ 30 % |

Пороги стартовые, уточнить после первого прогона. Меняешь промпт: подними `promptVersion` и сравни с прошлым результатом.
