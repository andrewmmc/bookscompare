import SwiftUI

/// The rounded, tinted icon square used by Settings-style rows.
struct IconTile: View {
    var systemImage: String
    var color: Color
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.55, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color, in: RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A Settings-style row label: icon tile, title and an optional trailing value.
struct SettingsRowLabel: View {
    var systemImage: String
    var color: Color
    var title: String
    var value: String?

    var body: some View {
        HStack(spacing: Spacing.sm) {
            IconTile(systemImage: systemImage, color: color)
            Text(title)
                .lineLimit(1)
            Spacer(minLength: Spacing.sm)
            if let value {
                Text(value)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
        }
    }
}
