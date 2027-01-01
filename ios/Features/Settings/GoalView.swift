import Foundation
import SwiftUI

struct GoalView: View {
    @State private var store: GoalStore
    @FocusState private var isEditing: Bool
    @Environment(\.dismiss) private var dismiss

    init(_ dependencies: Dependencies, suggestedKcal: Decimal? = nil) {
        _store = State(
            initialValue: GoalStore(
                diary: dependencies.diary, today: { dependencies.today },
                suggestedKcal: suggestedKcal))
    }

    var body: some View {
        Form {
            Section {
                Group {
                    NumberField(title: "Калории", unit: "ккал", text: $store.kcal)
                    NumberField(title: "Белок", unit: "г", text: $store.protein)
                    NumberField(title: "Углеводы", unit: "г", text: $store.carbs)
                    NumberField(title: "Жиры", unit: "г", text: $store.fat)
                }
                .focused($isEditing)
            } footer: {
                Text("Действует с сегодняшнего дня. Прошлые дни сравниваются со старой целью.")
            }
            if let error = store.error {
                Label(error, systemImage: "exclamationmark.circle")
            }
        }
        .themedForm()
        .navigationTitle("Цели")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить") {
                    if store.save() { dismiss() }
                }
            }
            // У цифровой клавиатуры нет своей кнопки закрытия.
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Готово") { isEditing = false }
            }
        }
        .onAppear(perform: store.load)
    }
}
