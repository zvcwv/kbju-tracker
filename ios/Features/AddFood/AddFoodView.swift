import KBJUCore
import SwiftUI

/// Окно добавления еды. Начинается с выбранного способа, заканчивается подтверждением.
struct AddFoodView: View {
    @State private var flow: AddFlow
    @Environment(\.dismiss) private var dismiss
    private let saved: () -> Void
    private let delete: (UUID) -> Void

    init(
        _ start: AddStart, _ dependencies: Dependencies, day: DayKey? = nil,
        saved: @escaping () -> Void = {}, delete: @escaping (UUID) -> Void
    ) {
        _flow = State(initialValue: AddFlow(start, dependencies, day: day))
        self.saved = saved
        self.delete = delete
    }

    var body: some View {
        NavigationStack(path: $flow.path) {
            root
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Закрыть", systemImage: "xmark") { dismiss() }
                    }
                }
                .navigationDestination(for: AddFlow.Step.self, destination: screen)
        }
        // Случайный свайп вниз не должен стереть разобранную еду.
        .interactiveDismissDisabled(!flow.path.isEmpty)
        .environment(\.timeZone, flow.dependencies.timeZone())
        .onDisappear(perform: flow.stop)
        .onChange(of: flow.isFinished) { dismiss() }
        .alert(
            "Не получилось",
            isPresented: Binding(
                get: { flow.queueError != nil }, set: { if !$0 { flow.queueError = nil } })
        ) {
            Button("Понятно") {}
        } message: {
            Text(flow.queueError ?? "")
        }
    }

    @ViewBuilder private var root: some View {
        switch flow.start {
        case .photo: PhotoView(flow)
        case .label: LabelView(flow, barcode: nil)
        case .barcode: BarcodeView(flow)
        case .text: TextFoodView(flow)
        case .food, .entry: confirm
        case .pending(let item):
            switch item.photo.kind {
            case .photo: PhotoView(flow)
            case .label: LabelView(flow, barcode: nil)
            }
        }
    }

    @ViewBuilder private func screen(_ step: AddFlow.Step) -> some View {
        switch step {
        case .confirm: confirm
        case .label(let barcode): LabelView(flow, barcode: barcode)
        case .form(let target): FoodFormView(flow, target: target)
        case .settings: RecognitionSettingsView(flow.dependencies)
        }
    }

    @ViewBuilder private var confirm: some View {
        if let store = flow.confirm {
            ConfirmView(
                store: store, flow: flow,
                close: {
                    saved()
                    dismiss()
                },
                delete: { id in
                    delete(id)
                    dismiss()
                })
        }
    }
}

#if DEBUG
    #Preview("Подтверждение") {
        if let dependencies = try? Demo.day.dependencies(),
            let food = try? dependencies.history.recentFoods(limit: 1).first
        {
            AddFoodView(.food(food), dependencies) { _ in }
        }
    }

    #Preview("Текст") {
        if let dependencies = try? Demo.day.dependencies() {
            AddFoodView(.text, dependencies) { _ in }
        }
    }

    #Preview("Фото") {
        if let dependencies = try? Demo.day.dependencies() {
            AddFoodView(.photo, dependencies) { _ in }
        }
    }

    #Preview("Штрихкод") {
        if let dependencies = try? Demo.day.dependencies() {
            AddFoodView(.barcode, dependencies) { _ in }
        }
    }
#endif
