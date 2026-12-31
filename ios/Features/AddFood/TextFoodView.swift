import KBJUCore
import SwiftUI

/// Текст и диктовка с клавиатуры, недавнее и вход в ручной ввод.
struct TextFoodView: View {
    private let flow: AddFlow
    @State private var store: TextStore
    @FocusState private var isEditing: Bool

    init(_ flow: AddFlow) {
        self.flow = flow
        _store = State(initialValue: TextStore(flow.dependencies))
    }

    var body: some View {
        Form {
            Section {
                TextField("2 яйца, рис 200 г, кимчи", text: $store.text, axis: .vertical)
                    .lineLimit(2...6)
                    .focused($isEditing)
                    .disabled(store.state == .running)
                    .accessibilityLabel("Что ты съел")
                Button("Распознать", action: analyze)
                    .disabled(!store.canAnalyze)
                RecognitionStatus(
                    state: store.state, retry: analyze,
                    openSettings: { flow.path.append(.settings) })
                Button("Ввести вручную") {
                    flow.enterManually(name: FoodQuery(store.text).name, amount: amount)
                }
            } footer: {
                Text("Можно на русском, корейском или вперемешку. Есть диктовка на клавиатуре.")
            }
            if !store.matches.isEmpty {
                foods("Уже было", store.matches)
            } else if !store.recent.isEmpty {
                foods("Недавнее", store.recent)
            }
        }
        .themedForm()
        .navigationTitle("Что ты съел?")
        .keyboardDoneButton($isEditing)
        .onAppear(perform: store.load)
    }

    private var amount: String { FoodQuery(store.text).amount?.shortText ?? "" }

    private func foods(_ title: String, _ foods: [FoodSuggestion]) -> some View {
        Section(title) {
            ForEach(foods) { food in
                Button {
                    flow.review([food])
                } label: {
                    FoodRow(food: food)
                }
            }
        }
    }

    private func analyze() {
        isEditing = false
        flow.run {
            if let foods = await store.analyze() { flow.review(foods) }
        }
    }
}
