import SwiftUI

/// Empty, error and placeholder states, using the system's `ContentUnavailableView`.
struct EmptyStateView: View {
    var systemImage: String
    var title: String
    var description: String
    var actionLabel: String?
    var action: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(description)
        } actions: {
            if let actionLabel, let action {
                Button(actionLabel, action: action)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(Theme.accent)
            }
        }
    }
}
