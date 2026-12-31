import SwiftUI

/// Цвета из docs/DESIGN.md. Только светлая тема.
enum Theme {
    static let background = Color(hex: 0xF6F7F9)
    static let surface = Color(hex: 0xFFFFFF)
    static let ink = Color(hex: 0x171A1F)
    static let inkSoft = Color(hex: 0x626B78)
    static let kcal = [Color(hex: 0xFF7A45), Color(hex: 0xFFB547)]
    static let protein = [Color(hex: 0x2F6BFF), Color(hex: 0x55C2FF)]
    static let carbs = Color(hex: 0x8A6CF0)
    static let fat = Color(hex: 0xE0A100)

    static let cardRadius: CGFloat = 24
    static let spacing: CGFloat = 16
}

extension Color {
    fileprivate init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

extension View {
    /// Непрозрачная карточка: на стекле цифры читаются плохо.
    func card() -> some View {
        padding(20)
            .frame(maxWidth: .infinity)
            .background(Theme.surface, in: .rect(cornerRadius: Theme.cardRadius))
    }

    /// Системная форма на фоне приложения, а не на сером фоне iOS.
    func themedForm() -> some View {
        scrollContentBackground(.hidden).background(Theme.background)
    }
}
