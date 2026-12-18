import SwiftUI

/// A system spinner with a label, centered over the content.
struct LoadingOverlay: View {
    var label: String

    var body: some View {
        ProgressView {
            Text(label)
                .font(.footnote)
                .multilineTextAlignment(.center)
        }
        .controlSize(.large)
        .padding(.horizontal, Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
}
