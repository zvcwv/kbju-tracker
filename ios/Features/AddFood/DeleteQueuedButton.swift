import SwiftUI

/// Убирает снимок из очереди. Видна, только если окно открыли из очереди.
struct DeleteQueuedButton: View {
    let flow: AddFlow
    @State private var isAsking = false

    var body: some View {
        if flow.queued != nil {
            Button("Удалить снимок", role: .destructive) { isAsking = true }
                // Вернуть снимок нельзя, поэтому спрашиваем.
                .confirmationDialog(
                    "Удалить снимок?", isPresented: $isAsking, titleVisibility: .visible
                ) {
                    Button("Удалить", role: .destructive, action: flow.deleteQueued)
                } message: {
                    Text("Еда с него в дневник не попадёт.")
                }
        }
    }
}
