import SwiftUI

/// Снимок над списком блюд. Прилетает с того места, где был на прошлом экране.
///
/// Системный zoom-переход тут не годится: внутри окна, которое само закрывается через zoom,
/// он на полсекунды прячет всё окно.
struct FlyingPhoto: View {
    let image: UIImage
    /// Где снимок стоял на прошлом экране. `nil`: лететь неоткуда.
    let source: CGRect?

    private enum Stage {
        case waiting, flying, landed
    }

    @State private var stage = Stage.waiting
    @State private var place = CGRect.zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Color.clear
            .frame(height: 160)
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .global)
            } action: {
                place = $0
            }
            .overlay { if stage != .waiting { photo } }
            // В полёте снимок выше карточек.
            .zIndex(1)
            .task {
                guard stage == .waiting else { return }
                guard source != nil, !reduceMotion else {
                    stage = .landed
                    return
                }
                // Своё место известно только после первого кадра, когда экран уже встал.
                try? await Task.sleep(for: .milliseconds(30))
                stage = .flying
                try? await Task.sleep(for: .milliseconds(20))
                withAnimation(Motion.smooth) { stage = .landed }
            }
            .accessibilityElement()
            .accessibilityLabel("Снимок")
            .accessibilityAddTraits(.isImage)
    }

    private var photo: some View {
        let frame = stage == .flying ? source ?? place : place
        return Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: frame.width, height: frame.height)
            .clipShape(.rect(cornerRadius: Theme.cardRadius))
            .offset(x: frame.midX - place.midX, y: frame.midY - place.midY)
    }
}
