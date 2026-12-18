import SwiftUI

/// Centered icon, title, description and an optional action, for empty, error and placeholder states.
struct EmptyStateView: View {
    var systemImage: String
    var title: String
    var description: String
    var actionLabel: String?
    var action: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.sm) {
                Image(systemName: systemImage)
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 72, height: 72)
                    .background(Theme.highlightSoft, in: Circle())
                    .padding(.bottom, Spacing.sm)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
                if let actionLabel, let action {
                    Button(actionLabel, action: action)
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .controlSize(.large)
                        .padding(.top, Spacing.md)
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.xxl)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical, alignment: .center) { length, _ in length }
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
