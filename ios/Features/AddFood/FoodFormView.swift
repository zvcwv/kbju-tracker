import KBJUCore
import SwiftUI

/// Поля одного блюда: ручной ввод, правка и замена на блюдо из истории.
struct FoodFormView: View {
    private let flow: AddFlow
    private let target: AddFlow.FormTarget
    private let startName: String
    @State private var form: FoodForm
    @State private var matches: [FoodSuggestion] = []
    @State private var error: String?
    @FocusState private var isEditing: Bool

    init(_ flow: AddFlow, target: AddFlow.FormTarget) {
        self.flow = flow
        self.target = target
        let form = flow.form(for: target)
        startName = form.name
        _form = State(initialValue: form)
    }

    var body: some View {
        Form {
            Section {
                TextField("Название", text: $form.name)
                NumberField(title: "Вес", unit: form.unit.title, text: $form.amount)
                Picker("Единица", selection: $form.unit) {
                    ForEach([AmountUnit.g, .ml], id: \.self) { Text($0.title).tag($0) }
                }
            }
            if !matches.isEmpty {
                Section(isEditingDish ? "Заменить на блюдо из истории" : "Уже было") {
                    ForEach(matches.prefix(4)) { food in
                        Button {
                            flow.pick(food, for: target)
                        } label: {
                            FoodRow(food: food)
                        }
                    }
                }
            }
            Section {
                Picker("Цифры указаны", selection: $form.basis) {
                    Text("На 100 \(form.unit.title)").tag(FoodForm.Basis.per100)
                    Text("На всю порцию").tag(FoodForm.Basis.portion)
                }
                .pickerStyle(.segmented)
                NumberField(title: "Калории", unit: "ккал", text: $form.kcal)
                NumberField(title: "Белок", unit: "г", text: $form.protein)
                NumberField(title: "Углеводы", unit: "г", text: $form.carbs)
                NumberField(title: "Жиры", unit: "г", text: $form.fat)
            } header: {
                Text("КБЖУ")
            } footer: {
                if let kcal = form.calculatedKcal {
                    Text("Калории посчитаем по БЖУ: \(kcal.wholeText) ккал")
                } else {
                    Text("Не знаешь калории, оставь поле пустым: посчитаем по БЖУ.")
                }
            }
            if let error {
                Label(error, systemImage: "exclamationmark.circle")
            }
        }
        .focused($isEditing)
        .themedForm()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(isManual ? "Дальше" : "Готово", action: submit)
            }
        }
        .keyboardDoneButton($isEditing)
        .onChange(of: form.name, initial: true) { _, name in
            // Само блюдо себе не замена.
            let isUnchanged = isEditingDish && name == startName
            matches =
                isUnchanged ? [] : (try? flow.dependencies.history.searchFoods(name)) ?? []
        }
    }

    private var isManual: Bool {
        if case .manual = target { true } else { false }
    }

    private var isEditingDish: Bool {
        if case .dish = target { true } else { false }
    }

    private var title: String {
        isEditingDish ? "Правка блюда" : isManual ? "Вручную" : "Новое блюдо"
    }

    private func submit() {
        do {
            let values = try form.checked()
            error = nil
            flow.submit(values, for: target)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Блюдо в списке: название, порция и источник.
struct FoodRow: View {
    let food: FoodSuggestion

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(food.name).foregroundStyle(Theme.ink)
                Text("\(food.grams.shortText) \(food.unit.title) · \(food.source.title)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            Text("\(food.total.kcal.wholeText) ккал")
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .combine)
    }
}
