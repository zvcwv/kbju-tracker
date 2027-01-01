import SwiftUI

extension View {
    /// Экран вырастает из элемента с тем же `id` и возвращается в него.
    /// С Reduce Motion остаётся обычный переход.
    func zoomTransition(from id: some Hashable, in space: Namespace.ID) -> some View {
        modifier(ZoomTransition(id: AnyHashable(id), space: space))
    }
}

private struct ZoomTransition: ViewModifier {
    let id: AnyHashable
    let space: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.navigationTransition(.zoom(sourceID: id, in: space))
        }
    }
}
