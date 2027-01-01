import KBJUCore
import SwiftUI

/// Этикетка: снимок и вопросы, если цифры непонятны.
struct LabelView: View {
    private let flow: AddFlow
    @State private var store: LabelStore
    @FocusState private var isEditing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ flow: AddFlow, barcode: Barcode?) {
        self.flow = flow
        _store = State(
            initialValue: LabelStore(flow.dependencies, barcode: barcode, queued: flow.queued))
    }

    var body: some View {
        Form {
            Section {
                PhotoInput(
                    image: store.image, hint: "Сними таблицу с КБЖУ",
                    isReading: store.state == .running,
                    onMove: { flow.photoFrame = $0 }
                ) { data in
                    flow.run { await store.use(data) }
                }
            }
            if let question = store.question { self.question(question) }
            Section {
                if store.image != nil, store.question == nil {
                    Button("Прочитать", action: analyze)
                        .disabled(store.state == .running)
                }
                RecognitionStatus(
                    state: store.state, retry: analyze,
                    openSettings: { flow.path.append(.settings) },
                    postpone: postpone)
                Button("Ввести вручную") { flow.enterManually() }
                DeleteQueuedButton(flow: flow)
            }
        }
        .focused($isEditing)
        .themedForm()
        .navigationTitle("Этикетка")
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDoneButton($isEditing)
        .onAppear {
            if flow.takesReadyAnswer() { analyze() }
        }
    }

    private func postpone() {
        guard let image = store.image else { return }
        flow.postpone(image, .label)
    }

    @ViewBuilder private func question(_ question: LabelStore.Question) -> some View {
        switch question {
        case .basis:
            Section {
                Button("На 100 \(unit)") { show(store.choose(.per100)) }
                Button("На одну порцию") { show(store.choose(.perServing)) }
                Button("На всю упаковку") { show(store.choose(.perPackage)) }
                error
            } header: {
                Text("На что указаны цифры?")
            } footer: {
                Text("Ищи рядом с таблицей: 100g당, 1회 제공량, 총 내용량.")
            }
        case .amount(let basis):
            Section(basis == .perServing ? "Сколько в одной порции?" : "Сколько в упаковке?") {
                NumberField(title: "Вес", unit: unit, text: $store.amountText)
                Button("Дальше") { show(store.answerAmount()) }
                error
            }
        case .missing(let nutrients):
            Section {
                ForEach(nutrients, id: \.self) { nutrient in
                    NumberField(
                        title: nutrient.title, unit: nutrient == .kcal ? "ккал" : "г",
                        text: Binding(
                            get: { store.fields[nutrient] ?? "" },
                            set: { store.fields[nutrient] = $0 }))
                }
                Button("Дальше") { show(store.answerMissing()) }
                error
            } header: {
                Text("Это не прочиталось")
            } footer: {
                Text("Спиши числа с этикетки как есть, пересчитывать не нужно.")
            }
        }
    }

    @ViewBuilder private var error: some View {
        if let error = store.error {
            Label(error, systemImage: "exclamationmark.circle")
        }
    }

    private var unit: String { store.unit.title }

    private func analyze() {
        flow.run { show(await store.analyze()) }
    }

    private func show(_ food: FoodSuggestion?) {
        guard let food else { return }
        isEditing = false
        withTransaction(\.disablesAnimations, !reduceMotion) {
            flow.review([food], photo: store.image)
        }
    }
}

extension Nutrient {
    fileprivate var title: String {
        switch self {
        case .kcal: "Калории"
        case .protein: "Белок"
        case .carbs: "Углеводы"
        case .fat: "Жиры"
        }
    }
}
