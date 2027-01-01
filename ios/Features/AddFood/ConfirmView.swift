import KBJUCore
import SwiftUI

/// Последний экран перед дневником: поправить граммы, заменить, убрать, записать.
struct ConfirmView: View {
    @Bindable var store: ConfirmStore
    let flow: AddFlow
    let close: () -> Void
    let delete: (UUID) -> Void
    @FocusState private var isEditing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.spacing) {
                if let photo = flow.photo, let image = UIImage(data: photo.jpeg) {
                    FlyingPhoto(image: image, source: flow.photoFrame)
                }
                ForEach($store.draft.dishes) { $dish in
                    if dish.isRemoved {
                        RemovedDish(name: dish.food.name) {
                            withAnimation(reduceMotion ? nil : Motion.snappy) {
                                dish.isRemoved = false
                            }
                        }
                    } else {
                        DishCard(
                            dish: $dish, canRemove: store.entry == nil,
                            edit: { flow.path.append(.form(.dish(dish.id))) }
                        )
                        .appearing(store.draft.dishes.firstIndex { $0.id == dish.id } ?? 0)
                    }
                }
                if store.entry == nil {
                    Button("Добавить блюдо", systemImage: "plus") {
                        flow.path.append(.form(.newDish))
                    }
                    .padding(.vertical, 4)
                }
                mealCard
                if let entry = store.entry {
                    Button("Удалить запись", role: .destructive) { delete(entry.id) }
                        .padding(.vertical, 4)
                }
            }
            .padding(Theme.spacing)
        }
        .focused($isEditing)
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .navigationTitle(store.entry == nil ? "Проверь и запиши" : "Запись")
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDoneButton($isEditing)
    }

    private var mealCard: some View {
        VStack(spacing: 14) {
            Picker("Приём пищи", selection: $store.draft.meal) {
                ForEach(Meal.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            // В будущем не едят: такая запись попала бы в завтрашний день.
            DatePicker(
                "Когда", selection: $store.draft.eatenAt, in: ...flow.dependencies.now())
        }
        .card()
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            if let error = store.error {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
            }
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(store.draft.total.kcal.wholeText) ккал")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .rollingDigits(store.draft.total.kcal.wholeText)
                    Text("белок \(store.draft.total.proteinG.wholeText) г")
                        .rollingDigits(store.draft.total.proteinG.wholeText)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                }
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("total")
                Spacer()
                Button {
                    if store.save() { close() }
                } label: {
                    Text(store.entry == nil ? "Записать" : "Сохранить")
                        .font(.headline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(store.draft.visible.isEmpty)
            }
        }
        // Крупнее панель заняла бы пол-экрана, а «Записать» рвалось бы на слоги.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Theme.surface)
        .overlay(alignment: .top) { Divider() }
    }
}

/// Одно блюдо: откуда цифры, вес, итог и предупреждения.
private struct DishCard: View {
    @Binding var dish: MealDraft.Dish
    let canRemove: Bool
    let edit: () -> Void
    @State private var isSliding = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(dish.food.name)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    // Источник виден всегда: оценку модели нельзя принять за точную цифру.
                    Text(
                        "\(dish.food.source.title) · \(dish.food.per100.kcal.wholeText)\u{A0}ккал на\u{A0}100\u{A0}\(unit)"
                    )
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Button("Изменить: \(dish.food.name)", systemImage: "pencil", action: edit)
                if canRemove {
                    Button("Убрать: \(dish.food.name)", systemImage: "xmark") {
                        withAnimation(reduceMotion ? nil : Motion.snappy) { dish.isRemoved = true }
                    }
                }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)

            NumberField(title: "Вес", unit: unit, text: $dish.amountText)
            slider
            let portion =
                textSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            portion {
                Button("−25 %") { dish.changeAmount(byPercent: -25) }
                Button("+25 %") { dish.changeAmount(byPercent: 25) }
                if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
                if let range = dish.food.gramsRange, range.lowerBound < range.upperBound {
                    Text(
                        "похоже на \(range.lowerBound.wholeText)–\(range.upperBound.wholeText) \(unit)"
                    )
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .disabled(dish.amount == nil)

            Text(numbers)
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
            ForEach(dish.warnings, id: \.self) { warning in
                Label(warning.text, systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
            }
        }
        .card()
    }

    /// КБЖУ меняются вместе с пальцем, каждые 10 г телефон коротко вздрагивает.
    private var slider: some View {
        Slider(
            value: Binding(get: { dish.sliderValue }, set: { dish.slide(to: $0) }),
            in: dish.sliderRange
        ) {
            Text("Вес: \(dish.food.name)")
        } onEditingChanged: {
            isSliding = $0
        }
        .accessibilityValue("\(dish.amountText) \(unit)")
        .sensoryFeedback(trigger: Int(dish.sliderValue / 10)) { _, _ in
            // Вес печатают или жмут «+25 %»: вибрация ни к чему.
            isSliding ? .selection : nil
        }
    }

    private var unit: String { dish.food.unit.title }

    private var numbers: String {
        let total = dish.total
        return "\(total.kcal.wholeText) ккал · белок \(total.proteinG.wholeText) · "
            + "углеводы \(total.carbsG.wholeText) · жиры \(total.fatG.wholeText) г"
    }
}

private struct RemovedDish: View {
    let name: String
    let restore: () -> Void

    var body: some View {
        HStack {
            Text("Убрано: \(name)").foregroundStyle(Theme.inkSoft)
            Spacer()
            Button("Вернуть", action: restore)
        }
        .padding(.horizontal, 20)
    }
}
