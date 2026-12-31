import SwiftUI

/// Строка формы с числом. При касании старое число выделяется: новое сразу его заменяет.
struct NumberField: View {
    let title: String
    let unit: String
    @Binding var text: String

    @State private var selection: TextSelection?
    @FocusState private var isFocused: Bool

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                TextField("0", text: $text, selection: $selection)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($isFocused)
                Text(unit).foregroundStyle(Theme.inkSoft)
            }
        }
        .task(id: isFocused) {
            guard isFocused, !text.isEmpty else { return }
            // Касание ставит курсор чуть позже фокуса и сняло бы выделение.
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            selection = TextSelection(range: text.startIndex..<text.endIndex)
        }
    }
}

#Preview {
    @Previewable @State var text = "2600"
    Form { NumberField(title: "Калории", unit: "ккал", text: $text) }
}
