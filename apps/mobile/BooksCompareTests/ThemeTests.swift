import SwiftUI
import Testing
import UIKit
@testable import BooksCompare

struct ThemeTests {
    /// SwiftUI resolves colors on its async render thread (for example while a spinner animates),
    /// so dynamic colors must not be main-actor isolated.
    @Test func resolvesDynamicColorsOffTheMainThread() async {
        let colors = [Theme.accent, Theme.accentDeep, Theme.highlight, Theme.highlightSoft, Theme.success, Theme.danger]
        let resolved = await Task.detached {
            colors.map { color in
                (
                    UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)),
                    UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
                )
            }
        }.value
        #expect(resolved.first?.0 == UIColor(rgb: 0xCA5D3B))
        #expect(resolved.first?.1 == UIColor(rgb: 0xE87A5A))
    }
}
