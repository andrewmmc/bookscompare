import Foundation
import Observation

enum AppTab: Hashable {
    case search
    case favourites
    case about
}

/// An in-app web page (a bookstore page or an About link).
struct WebPage: Hashable {
    var title: String
    var url: String
    var showsShare: Bool

    /// The supported bookstores' sites, including subdomains such as `search.books.com.tw`.
    static let bookstoreDomains = ["books.com.tw", "kingstone.com.tw", "cite.com.tw", "eslite.com"]

    /// Whether the URL is an https page on a bookstore site. Deep links may open only these pages
    /// in the app, so a link from elsewhere can't show another site under a store's title.
    static func isBookstoreURL(_ urlString: String) -> Bool {
        guard let components = URLComponents(string: urlString), components.scheme?.lowercased() == "https",
              let host = components.host?.lowercased()
        else {
            return false
        }
        return bookstoreDomains.contains { host == $0 || host.hasSuffix(".\($0)") }
    }
}

enum Route: Hashable {
    case searchResult(SearchQuery)
    case webPage(WebPage)
    case scanner
    case history
    case settings
    case languagePreferences
    case openLinksPreferences
    case themePreferences
    case storePreferences
    case bookTypePreferences
}

enum SearchMode: String, Hashable {
    case isbn
    case title
}

/// Navigation state for the tabs, and the two-pane home on wide windows (such as an open iPhone Duo).
@Observable
final class Router {
    var selectedTab: AppTab = .search
    var homePath: [Route] = []
    var favouritesPath: [Route] = []
    var aboutPath: [Route] = []

    /// Whether the home tab shows the search form and result side by side.
    var isHomeSplit = false
    /// The search shown in the result pane while split.
    var splitSelection: SearchQuery?
    /// A store page opened from the split result: the result moves to the leading pane.
    var splitPage: WebPage?

    var searchMode: SearchMode = .isbn
    var isbnText = ""
    var titleText = ""

    /// Shows a search result: beside the form while split, otherwise pushed on the home stack.
    func showResult(_ query: SearchQuery, page: WebPage? = nil, replacingTop: Bool = false) {
        selectedTab = .search
        if isHomeSplit {
            splitSelection = query
            splitPage = page
            homePath.removeAll()
            syncForm(with: query)
            return
        }
        if replacingTop, !homePath.isEmpty {
            homePath.removeLast()
        }
        homePath.append(.searchResult(query))
        if let page {
            homePath.append(.webPage(page))
        }
    }

    func syncForm(with query: SearchQuery) {
        switch query {
        case .isbn(let isbn):
            searchMode = .isbn
            isbnText = isbn
        case .title(let title):
            searchMode = .title
            titleText = title
        }
    }

    /// Moves between the two-pane and stacked home, like a collapsing split view.
    func setHomeSplit(_ split: Bool) {
        guard split != isHomeSplit else {
            return
        }
        isHomeSplit = split
        if split {
            guard case .searchResult(let query)? = homePath.first, homePath.count <= 2 else {
                return
            }
            var page: WebPage?
            if homePath.count == 2 {
                guard case .webPage(let webPage) = homePath[1] else { return }
                page = webPage
            }
            splitSelection = query
            splitPage = page
            homePath.removeAll()
            syncForm(with: query)
        } else if let query = splitSelection, homePath.isEmpty {
            homePath = [.searchResult(query)] + (splitPage.map { [.webPage($0)] } ?? [])
            splitPage = nil
        }
    }

    /// `bookscompare:///?isbn=…`, `?title=…` (optionally with `pageTitle` and a bookstore `pageUrl`),
    /// `bookscompare:///history`, `bookscompare:///favourites` and `bookscompare:///about`.
    func handle(_ url: URL) {
        guard url.scheme?.lowercased() == "bookscompare" else {
            return
        }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let destination = [url.host(), components?.path]
            .compactMap { $0?.trimmingCharacters(in: CharacterSet(charactersIn: "/")) }
            .first { !$0.isEmpty }?
            .lowercased()
        func item(_ name: String) -> String? {
            components?.queryItems?.first { $0.name == name }?.value.flatMap { $0.isEmpty ? nil : $0 }
        }

        switch destination {
        case "about":
            selectedTab = .about
            aboutPath.removeAll()
        case "favourites":
            selectedTab = .favourites
            favouritesPath.removeAll()
        case "history":
            selectedTab = .search
            homePath = [.history]
        default:
            let query: SearchQuery? = if let isbn = item("isbn") {
                .isbn(ISBN.normalize(isbn))
            } else if let title = item("title") {
                .title(title)
            } else {
                nil
            }
            selectedTab = .search
            homePath.removeAll()
            guard let query else {
                splitSelection = nil
                splitPage = nil
                return
            }
            let page = item("pageUrl")
                .flatMap { WebPage.isBookstoreURL($0) ? $0 : nil }
                .map { WebPage(title: item("pageTitle") ?? "", url: $0, showsShare: true) }
            showResult(query, page: page)
        }
    }
}
