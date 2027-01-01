import SwiftUI

/// Стеклянная кнопка «+», которая раскрывается в четыре способа.
struct AddMenu: View {
    @Binding var isOpen: Bool
    let open: (AddStart) -> Void

    @Namespace private var glass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassEffectContainer(spacing: 16) {
            VStack(alignment: .trailing, spacing: 14) {
                if isOpen {
                    ForEach(AddStart.menu) { start in
                        Button {
                            toggle()
                            open(start)
                        } label: {
                            Label(start.title, systemImage: start.icon)
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                                .padding(.horizontal, 20)
                                .frame(minHeight: 52)
                        }
                        .glassEffect(.regular.interactive())
                        .glassEffectID(start.id, in: glass)
                    }
                }
                Button(action: toggle) {
                    Image(systemName: "plus")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(isOpen ? 45 : 0))
                        .frame(width: 60, height: 60)
                }
                .glassEffect(.regular.tint(Theme.protein[0]).interactive())
                .glassEffectID("plus", in: glass)
                .accessibilityLabel(isOpen ? "Закрыть меню" : "Добавить еду")
            }
        }
        // Жест «назад» в VoiceOver закрывает меню.
        .accessibilityAction(.escape) { if isOpen { toggle() } }
    }

    private func toggle() {
        withAnimation(reduceMotion ? nil : Motion.snappy) { isOpen.toggle() }
    }
}

#Preview {
    @Previewable @State var isOpen = true
    AddMenu(isOpen: $isOpen) { _ in }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding()
        .background(Theme.background)
}
