import SwiftUI

/// Empty, error and placeholder states, using the system's `ContentUnavailableView`, with an optional
/// primary action, an optional secondary action, and pull to refresh.
struct EmptyStateView: View {
    var systemImage: String
    var title: String
    var description: String
    var actionLabel: String?
    var actionSystemImage: String?
    var isActionInProgress = false
    var action: (() -> Void)?
    var secondaryActionLabel: String?
    var secondaryAction: (() -> Void)?
    var onRefresh: (() async -> Void)?

    var body: some View {
        if let onRefresh {
            ScrollView {
                content
                    .containerRelativeFrame([.horizontal, .vertical])
            }
            .refreshable { await onRefresh() }
        } else {
            content
        }
    }

    private var content: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(description)
        } actions: {
            if let actionLabel, let action {
                Button(action: action) {
                    HStack(spacing: Spacing.xs) {
                        if isActionInProgress {
                            ProgressView()
                                .tint(.white)
                        } else if let actionSystemImage {
                            Image(systemName: actionSystemImage)
                        }
                        Text(actionLabel)
                    }
                    .font(.headline)
                    .frame(minWidth: 180)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(Theme.accent)
                .disabled(isActionInProgress)
                .animation(.snappy, value: isActionInProgress)
            }
            if let secondaryActionLabel, let secondaryAction {
                Button(secondaryActionLabel, action: secondaryAction)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderless)
                    .tint(Theme.accent)
            }
        }
    }
}
