import SwiftUI

/// System tab bar (Liquid Glass on iOS 26+, which iOS moves to a side rail where it fits better).
struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(Router.self) private var router
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        @Bindable var router = router
        @Bindable var app = app
        TabView(selection: $router.selectedTab) {
            HomeTab()
                .tint(Theme.systemTint)
                .tabItem { Label(L("navigation.tabs.home"), systemImage: "magnifyingglass") }
                .tag(AppTab.search)
            FavouritesTab()
                .tint(Theme.systemTint)
                .tabItem { Label(L("navigation.tabs.favourites"), systemImage: "heart") }
                .tag(AppTab.favourites)
            AboutTab()
                .tint(Theme.systemTint)
                .tabItem { Label(L("navigation.tabs.about"), systemImage: "info.circle") }
                .tag(AppTab.about)
        }
        .tint(Theme.accent)
        .environment(\.locale, app.language.locale)
        .alert(L("common.externalLink.errorTitle"), isPresented: $app.externalLinkFailed) {
            Button(L("common.externalLink.errorAction"), role: .cancel) {}
        } message: {
            Text(L("common.externalLink.errorDescription"))
        }
        .onChange(of: app.preferences.themeMode, initial: true) { _, mode in
            WindowAppearance.apply(mode)
        }
        .onChange(of: colorScheme, initial: true) { _, scheme in
            Analytics.register(["themeScheme": scheme == .dark ? "dark" : "light"])
        }
    }
}
