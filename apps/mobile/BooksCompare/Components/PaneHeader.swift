import SwiftUI

/// A bar for one pane of the two-pane home, where the stack's navigation bar would span both panes.
struct PaneHeader<Leading: View, Trailing: View>: View {
    var title: String
    var large = false
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            HStack(spacing: Spacing.xs) {
                leading
                if !large {
                    Text(title)
                        .font(.headline)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                } else {
                    Spacer()
                }
                trailing
            }
            .frame(minHeight: 44)
            if large {
                Text(title)
                    .font(.largeTitle.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.xs)
        .buttonStyle(.borderless)
        .tint(.primary)
        .labelStyle(.iconOnly)
        .imageScale(.large)
        .background(.bar)
    }
}
