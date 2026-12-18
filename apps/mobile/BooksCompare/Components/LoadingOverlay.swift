import SwiftUI

/// A spinner and label on a translucent card, centered over the content.
struct LoadingOverlay: View {
    var label: String

    var body: some View {
        VStack(spacing: Spacing.xs) {
            ProgressView()
                .controlSize(.large)
            Text(label)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .padding(.top, Spacing.xxs)
        }
        .padding(Spacing.md)
        .frame(minWidth: 120, minHeight: 120)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }
}
