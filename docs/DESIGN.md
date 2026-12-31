# Дизайн

Светлый, воздушный, спокойный. Плавность уровня Toss, материал Liquid Glass, два кольца как главный элемент. Вдохновляемся ощущением: чужие логотипы, иконки и экраны не копируем.

## Цвета

| Токен | Значение | Где |
|---|---|---|
| `bg` | `#F6F7F9` | Фон |
| `surface` | `#FFFFFF` | Карточки |
| `ink` | `#171A1F` | Текст |
| `inkSoft` | `#626B78` | Подписи |
| `kcalA → kcalB` | `#FF7A45 → #FFB547` | Кольцо ккал |
| `proteinA → proteinB` | `#2F6BFF → #55C2FF` | Кольцо белка, главная кнопка |
| `carbs` | `#8A6CF0` | Полоска углеводов |
| `fat` | `#E0A100` | Полоска жиров |

Только светлая тема в v1. Цвет никогда не единственный сигнал: рядом всегда цифра и подпись.

## Шрифт

Системный SF. Большие цифры: `.rounded`, `.bold`, `monospacedDigit()`. Dynamic Type поддерживается, корейский текст не обрезается.

## Liquid Glass

- Стекло только на слое управления: таб-бар, кнопка «+», меню добавления, кнопки на камере.
- Карточки с едой непрозрачные, иначе цифры плохо читаются.
- Стекло на стекло не кладём.
- Несколько стеклянных элементов рядом: внутри `GlassEffectContainer`.
- Кнопка «+» раскрывается в 4 действия через `glassEffectID` и `@Namespace`.
- Стандартные `TabView`, `toolbar`, `sheet` получают стекло сами, не переписывать.

```swift
GlassEffectContainer(spacing: 16) {
    if isOpen {
        ForEach(AddAction.allCases) { action in
            Button { open(action) } label: {
                Image(systemName: action.icon).frame(width: 52, height: 52)
            }
            .glassEffect(.regular.interactive())
            .glassEffectID(action.id, in: glass)
            .accessibilityLabel(action.title)
        }
    }
    Button { withAnimation(Motion.snappy) { isOpen.toggle() } } label: {
        Image(systemName: "plus")
            .rotationEffect(.degrees(isOpen ? 45 : 0))
            .frame(width: 60, height: 60)
    }
    .glassEffect(.regular.tint(Theme.protein).interactive())
    .glassEffectID("plus", in: glass)
}
```

## Кольца

- Внешнее ккал, внутреннее белок. Толщина 22 pt, зазор 6 pt, круглые концы.
- Больше 100 %: второй виток поверх первого с мягкой тенью на конце.
- В центре остаток: «ещё 820 ккал», после цели «цель есть, +140».
- Тап по кольцу меняет центр: остаток, съедено, процент.
- Закрыл кольцо: один короткий пульс и `.sensoryFeedback(.success)`. Без конфетти каждый раз.
- VoiceOver читает: «Калории: 1780 из 2600, 68 процентов».

Гайдлайны Apple отдают кольца активности под данные Move, Exercise, Stand. Поэтому у нас два кольца, свои цвета и не стиль иконки Fitness. Для личного приложения это неважно, но пригодится для App Store.

```swift
struct ProgressRing: View {
    let progress: Double
    let colors: [Color]
    let lineWidth: CGFloat
    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(colors[0].opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(shown, 1))
                .stroke(
                    AngularGradient(colors: colors, center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .onAppear { update(progress) }
        .onChange(of: progress) { _, value in update(value) }
    }

    private func update(_ value: Double) {
        withAnimation(reduceMotion ? nil : Motion.ring) { shown = value }
    }
}
```

Это основа. Второй виток и стык градиента доделать в фазе 6.

## Движение

```swift
enum Motion {
    static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.82)
    static let smooth = Animation.spring(response: 0.48, dampingFraction: 0.90)
    static let ring   = Animation.spring(response: 0.90, dampingFraction: 0.85)
}
```

| Где | Что происходит |
|---|---|
| Открытие «Сегодня» | Кольца заполняются, цифры докручиваются до значения |
| Смена цифр | `.contentTransition(.numericText(value:))` |
| Заголовки | Кинетический текст: слова выезжают снизу, шаг 40 мс, до 400 мс целиком |
| Фото → подтверждение | Снимок перелетает в карточку: `matchedGeometryEffect` или zoom-переход |
| Распознавание | Блик по снимку, строки блюд появляются по одной |
| Ползунок граммов | КБЖУ меняются вместе с пальцем, лёгкая вибрация каждые 10 г |
| «Записать» | Карточка сжимается к кольцу, кольцо дорастает |
| День → месяц | Кольцо дня уменьшается в клетку календаря |

Правила:

- Анимация объясняет, что изменилось. Ввод она никогда не блокирует.
- Любую анимацию можно прервать новым касанием.
- Reduce Motion: вместо движения мягкое появление.
- Кинетический текст только на заголовках и итогах, не на списках.
- Цель 60 кадров в секунду и выше, проверка в Instruments на телефоне.

## Числа в формах

Касание поля выделяет старое число: новое сразу его заменяет. Для этого есть `NumberField`. Очевидная опечатка (цель 30 миллионов ккал) не сохраняется.

## Состояния каждого экрана

Загрузка, пусто, ошибка, без сети. Пустой день: «Что было на завтрак?» и кнопка камеры. Ошибка говорит, что делать дальше.

У экранов с распознаванием ещё два состояния:

| Состояние | Что видно | Главная кнопка |
|---|---|---|
| Нет ключа | «Добавь ключ Gemini, это бесплатно» | «Открыть настройки» |
| Лимит кончился | «Бесплатный лимит на сегодня кончился. Обновится в 17:00.» | «Ввести вручную» |

Лимит это не авария: спокойный тон, без красного. Снимок и введённый текст остаются на экране. Время берётся из кода, 17:00 тут пример. Все тексты ошибок: `docs/AI_FOOD.md`.

## Источник цифр

| Источник | Подпись |
|---|---|
| label | С этикетки |
| off | Из базы Open Food Facts |
| ai_estimate | Примерно |
| manual | Вручную |

В версии 2 добавятся `mfds` («Из базы») и `web` («Из интернета», тап открывает ссылку).
