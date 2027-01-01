import KBJUCore
import SwiftUI

/// Окно нового взвешивания.
struct WeightForm: View {
    let store: WeightStore
    @State private var text = ""
    @State private var date: Date
    @FocusState private var isEditing: Bool
    @Environment(\.dismiss) private var dismiss

    init(_ store: WeightStore) {
        self.store = store
        _date = State(initialValue: store.now)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NumberField(title: "Вес", unit: "кг", text: $text)
                        .focused($isEditing)
                    DatePicker(
                        "День", selection: $date, in: ...store.now, displayedComponents: .date)
                } footer: {
                    Text("Лучше утром, до еды. На один день один вес: новый заменит старый.")
                }
                if let error = store.saveError {
                    Label(error, systemImage: "exclamationmark.circle")
                }
            }
            .themedForm()
            .navigationTitle("Взвешивание")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        if store.save(text, on: date) { dismiss() }
                    }
                }
            }
        }
        .environment(\.timeZone, store.timeZone)
        .presentationDetents([.medium, .large])
        .onAppear {
            store.clearSaveError()
            isEditing = true
        }
    }
}
