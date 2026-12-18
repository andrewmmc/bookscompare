import SwiftUI

extension View {
    /// Destinations for every stack route. `push` appends to the stack showing the route.
    func routeDestinations(push: @escaping (Route) -> Void) -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .searchResult(let query):
                SearchResultView(query: query) { push(.webPage($0)) }
            case .webPage(let page):
                WebPageScreen(page: page)
            case .scanner:
                BarcodeScannerView()
            case .history:
                HistoryView()
            case .settings:
                SettingsView()
            case .languagePreferences:
                LanguagePreferencesView()
            case .openLinksPreferences:
                OpenLinksPreferencesView()
            case .themePreferences:
                ThemePreferencesView()
            case .storePreferences:
                StorePreferencesView()
            case .bookTypePreferences:
                BookTypePreferencesView()
            }
        }
    }
}
