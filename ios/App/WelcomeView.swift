import SwiftUI

/// Временный экран фазы 0. В фазе 3 его заменит «Сегодня».
struct WelcomeView: View {
    let info: AppInfo

    var body: some View {
        VStack(spacing: 8) {
            Text(info.name)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
            Text(info.versionText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0xF6 / 255, green: 0xF7 / 255, blue: 0xF9 / 255))
    }
}

#Preview {
    WelcomeView(info: AppInfo(infoDictionary: [:]))
}
