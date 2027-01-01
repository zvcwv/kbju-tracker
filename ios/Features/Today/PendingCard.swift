import KBJUCore
import SwiftUI

/// Снимки из очереди. Готовый ведёт на подтверждение, остальные на экран снимка:
/// там можно попробовать ещё раз, вписать еду руками или удалить снимок.
struct PendingCard: View {
    let items: [PhotoQueue.Item]
    let text: (PhotoQueue.Item) -> String
    let title: (PendingPhoto) -> String
    let open: (PhotoQueue.Item) -> Void

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text("Снимки в очереди")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                ForEach(items) { item in
                    Divider()
                    Button {
                        open(item)
                    } label: {
                        row(item).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    // Запрос уже ушёл, второй за тот же снимок не нужен.
                    .disabled(item.isRunning)
                    .accessibilityHint(item.isReady ? "Открывает проверку" : "Открывает снимок")
                }
            }
            .card()
        }
    }

    private func row(_ item: PhotoQueue.Item) -> some View {
        HStack(spacing: 14) {
            icon(item)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title(item.photo)).foregroundStyle(Theme.ink)
                Text(text(item))
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkSoft)
                .accessibilityHidden(true)
        }
        .multilineTextAlignment(.leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func icon(_ item: PhotoQueue.Item) -> some View {
        if item.isRunning {
            ProgressView()
        } else {
            Image(systemName: symbol(item))
                .font(.title3)
                .foregroundStyle(item.isReady ? Color.accentColor : Theme.inkSoft)
        }
    }

    private func symbol(_ item: PhotoQueue.Item) -> String {
        switch item.outcome {
        case .photo, .label: "checkmark.circle.fill"
        case .stopped: "info.circle"
        case .paused, nil: "clock"
        }
    }
}
