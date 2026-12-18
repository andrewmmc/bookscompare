import Foundation
import Observation

/// Loads one search and records it in history, like the former `SearchResultScreen` hooks.
@Observable
final class SearchResultModel {
    let query: SearchQuery
    private(set) var data: SearchResultData?
    private(set) var error: (any Error)?
    private(set) var isLoading = false
    private(set) var isRefreshing = false

    @ObservationIgnored private var trackedState: String?
    @ObservationIgnored private var recordedTitleHistory = false
    @ObservationIgnored private var recordedIsbnHistory: String?

    init(query: SearchQuery) {
        self.query = query
    }

    /// Shows any cached result at once, then fetches the latest prices.
    func load(app: AppModel) async {
        recordTitleHistory(app: app)
        if data == nil, let cached = app.cachedResult(for: query) {
            data = cached
        }
        isLoading = data == nil
        defer { isLoading = false }
        do {
            data = try await app.fetchResult(for: query)
            error = nil
        } catch {
            guard !Self.isCancellation(error) else { return }
            self.error = error
        }
        trackOutcome(app: app)
        recordIsbnHistory(app: app)
    }

    /// Pull to refresh / retry.
    func refresh(app: AppModel) async {
        isRefreshing = true
        defer { isRefreshing = false }
        await load(app: app)
    }

    func offers(preferences: Preferences, sortMode: ResultSortMode) -> [BookOffer] {
        let filtered = SearchResultLogic.filter(
            data?.offers ?? [],
            preferredSources: preferences.preferredSources,
            preferredBookTypes: preferences.preferredBookTypes
        )
        return SearchResultLogic.sort(filtered, mode: sortMode, preferredSources: preferences.preferredSources)
    }

    private func resultCount(app: AppModel) -> Int {
        offers(preferences: app.preferences, sortMode: .price).count
    }

    private func recordTitleHistory(app: AppModel) {
        guard case .title(let title) = query, !recordedTitleHistory else { return }
        recordedTitleHistory = true
        app.addHistory(.title(title))
    }

    private func recordIsbnHistory(app: AppModel) {
        guard case .isbn(let isbn) = query, error == nil, let data else { return }
        let title = data.bookTitle
        let key = "\(isbn):\(title)"
        guard recordedIsbnHistory != key else { return }
        recordedIsbnHistory = key
        app.addHistory(.isbn(isbn, title: title.isEmpty ? nil : title))
    }

    private func trackOutcome(app: AppModel) {
        let searchType = query.searchType
        let count = resultCount(app: app)
        let state = if error != nil {
            "\(searchType):error"
        } else if data != nil {
            "\(searchType):\(count > 0 ? "loaded" : "empty"):\(count)"
        } else {
            "\(searchType):idle"
        }
        guard trackedState != state else { return }
        trackedState = state
        if error != nil {
            Analytics.track("search_result_error", ["searchType": searchType])
        } else if data != nil {
            if count > 0 {
                Analytics.track("search_result_loaded", ["searchType": searchType, "resultCount": count])
            } else {
                Analytics.track("search_result_empty", ["searchType": searchType])
            }
        }
    }

    private static func isCancellation(_ error: any Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }
}
