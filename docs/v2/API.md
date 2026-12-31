# API v1

> **Версия 2, сейчас не делаем.** Контракт между iOS и сервером. В версии 1 сервера нет.

Все запросы, кроме `/health`, требуют `Authorization: Bearer <APP_TOKEN>`. Даты `YYYY-MM-DD`, время ISO 8601 с поясом. Числа КБЖУ округляются до 0,1 только в ответе.

| Метод | Путь | Что делает |
|---|---|---|
| GET | `/health` | Жив ли сервер и БД |
| POST | `/v1/analyses/photo` | multipart: `image`, `total_grams?`, `hint?` |
| POST | `/v1/analyses/label` | multipart: `image` |
| POST | `/v1/analyses/text` | `{"text": "2 яйца, рис 200 г"}` |
| GET | `/v1/foods/barcode/{code}` | Продукт по штрихкоду |
| GET | `/v1/foods/search?q=` | Своя история, потом база 식약처 |
| GET | `/v1/foods/recent` | 20 частых продуктов с обычной порцией |
| PUT | `/v1/entries/{id}` | Создать или обновить, идемпотентно |
| DELETE | `/v1/entries/{id}` | Мягкое удаление |
| POST | `/v1/entries/{id}/restore` | Отмена удаления |
| GET | `/v1/days/{date}` | Записи, итоги, цель дня |
| GET | `/v1/months/{yyyy-mm}` | Итоги по дням и средние |
| GET, PUT | `/v1/goals` | Текущая цель / новая с даты |
| GET, PUT | `/v1/weights/{date}` | Вес за день |
| GET | `/v1/goals/advice` | Подсказка по весу |
| GET | `/v1/export.csv?from=&to=` | Экспорт |

## Ответ любого анализа

```json
{
  "analysis_id": "0b0e6c1e-6f0b-4c3e-9a55-0d3f7a1c2b11",
  "items": [
    {
      "index": 0,
      "food_id": null,
      "name": "Рис варёный",
      "name_ko": "쌀밥",
      "grams": 210,
      "grams_low": 170,
      "grams_high": 250,
      "per_100": {"kcal": 146, "protein_g": 2.7, "carbs_g": 32.0, "fat_g": 0.3},
      "total": {"kcal": 306.6, "protein_g": 5.7, "carbs_g": 67.2, "fat_g": 0.6},
      "source": "mfds",
      "source_ref": "код продукта или URL",
      "confidence": "medium",
      "warnings": []
    }
  ]
}
```

Числа в примере условные. `warnings`: `energy_mismatch`, `grams_guessed`, `label_partly_unreadable`, `basis_unclear`.

## Запись

`PUT /v1/entries/{id}`

```json
{
  "name": "Рис варёный",
  "food_id": null,
  "analysis_id": "0b0e6c1e-6f0b-4c3e-9a55-0d3f7a1c2b11",
  "item_index": 0,
  "grams": 200,
  "per_100": {"kcal": 146, "protein_g": 2.7, "carbs_g": 32.0, "fat_g": 0.3},
  "source": "mfds",
  "origin": "photo",
  "meal": "lunch",
  "eaten_at": "2027-01-04T13:10:00+09:00",
  "updated_at": "2027-01-04T13:11:02+09:00"
}
```

Итоги сервер считает сам: `per_100 * grams / 100`. Если итог отличается от предсказания анализа, создаётся строка в `corrections`.

## Месяц

```json
{
  "month": "2027-01",
  "days": [{"date": "2027-01-04", "kcal": 2480, "protein_g": 118, "goal_kcal": 2600, "goal_protein_g": 120}],
  "logged_days": 1,
  "avg_kcal": 2480,
  "avg_protein_g": 118,
  "protein_goal_days": 0
}
```

Средние только по дням, где есть записи. День «в цели по белку» при ≥ 100 % цели.

## Ошибки

```json
{"error": {"code": "ai_unavailable", "message": "Не удалось распознать. Попробуй ещё раз или введи текстом."}}
```

| HTTP | code |
|---|---|
| 401 | `unauthorized` |
| 404 | `not_found` |
| 409 | `stale_update` (на сервере более новая версия) |
| 413, 415 | `image_too_large`, `image_type` |
| 422 | `validation`, `no_food_found` |
| 429 | `ai_daily_limit` |
| 502, 504 | `ai_unavailable`, `ai_timeout` |
