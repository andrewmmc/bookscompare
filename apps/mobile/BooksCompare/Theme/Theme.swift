import SwiftUI
import UIKit

/// Brand colors from the former `theme/colors.ts`. Structural colors use iOS system colors.
enum Theme {
    static let accent = Color(light: 0xCA5D3B, dark: 0xE87A5A)
    /// Tint for screen content: the system blue, so native controls look native under the orange tab bar.
    static let systemTint = Color.blue
    static let accentDeep = Color(light: 0x8B3A22, dark: 0xF0A088)
    static let highlight = Color(light: 0xF5D8C7, dark: 0x4B2F26)
    static let highlightSoft = Color(light: 0xF5EFE5, dark: 0x2A211D)
    static let success = Color(light: 0x5E7F5D, dark: 0x78A076)
    static let danger = Color(light: 0xD33D2E, dark: 0xFF453A)
}

enum Spacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48
}

// Nonisolated: SwiftUI resolves dynamic colors on its render thread, not only the main thread.
nonisolated extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: .dynamic(light: light, dark: dark))
    }
}

nonisolated extension UIColor {
    static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
        }
    }

    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension ThemeMode {
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Applies the theme preference to every window, so UIKit-presented UI (alerts, menus, share
/// sheets) follows it as well as SwiftUI.
@MainActor
enum WindowAppearance {
    static func apply(_ mode: ThemeMode) {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = mode.interfaceStyle
            }
        }
    }
}
