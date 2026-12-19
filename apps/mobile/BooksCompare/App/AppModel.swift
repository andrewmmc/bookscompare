import Foundation
import Observation
import UIKit

/// App-wide state: preferences, history and favourites, kept in local storage and synced through
/// iCloud. Views read it from the environment.
@Observable
final class AppModel {
    private(set) var preferences: Preferences
    private(set) var history: [HistoryEntry]
    private(set) var favourites: [Favourite]
    var externalLinkFailed = false

    @ObservationIgnored let local: LocalStore
    @ObservationIgnored let sync: ICloudSync
    @ObservationIgnored let api: APIClient
    @ObservationIgnored private let now: () -> Int64
    @ObservationIgnored private var responseCache: [String: SearchResultData] = [:]
    /// Cache keys from oldest to newest.
    @ObservationIgnored private var responseCacheOrder: [String] = []
    /// Results shown at once when a search is opened again, before the latest prices load.
    static let responseCacheLimit = 30
    @ObservationIgnored private var retriedPendingRemoteData = false
    @ObservationIgnored private var hasBecomeActive = false

    init(local: LocalStore, cloud: KeyValueStoring, api: APIClient = APIClient(), now: @escaping () -> Int64 = Clock.nowMilliseconds) {
        self.local = local
        self.sync = ICloudSync(local: local, cloud: cloud, now: now)
        self.api = api
        self.now = now
        preferences = local.loadPreferences()
        history = local.loadHistory()
        favourites = local.loadFavourites()
        applyLanguage()
    }

    static func live() -> AppModel {
        let storage = UserDefaultsStore()
        LegacyStorageMigration.migrateIfNeeded(
            into: storage,
            directories: LegacyStorageMigration.storageDirectories(bundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        )
        NSUbiquitousKeyValueStore.default.synchronize()
        let model = AppModel(local: LocalStore(storage: storage), cloud: UbiquitousKeyValueStore())
        Analytics.setEnabled(model.preferences.analyticsEnabled)
        return model
    }

    var language: SupportedLocale {
        SupportedLocale.resolve(preferences.languagePreference)
    }

    func applyLanguage() {
        Localizer.shared.apply(language)
    }

    // MARK: Preferences

    /// Saves a preference change. Synced preferences are pushed to iCloud.
    func updatePreferences(_ change: (inout Preferences) -> Void) {
        var next = preferences
        change(&next)
        guard next != preferences else {
            return
        }
        let previous = preferences
        local.savePreferences(next, updatedAt: now())
        preferences = next
        if next.languagePreference != previous.languagePreference {
            applyLanguage()
        }
        if next.analyticsEnabled != previous.analyticsEnabled {
            Analytics.setEnabled(next.analyticsEnabled)
        }
        if next.syncable != previous.syncable {
            sync.syncPreferences(next)
        }
        if next.icloudSyncEnabled, !previous.icloudSyncEnabled {
            runCloudSync()
        }
    }

    // MARK: History

    func addHistory(_ input: HistoryInput) {
        guard let next = HistoryList.adding(input, to: history, now: now()) else {
            return
        }
        saveHistory(next, mergeRemote: true)
    }

    func removeHistory(_ entry: HistoryEntry) {
        saveHistory(HistoryList.removing(entry, from: history), mergeRemote: false)
    }

    func restoreHistory(_ entry: HistoryEntry) {
        saveHistory(HistoryList.restoring(entry, into: history), mergeRemote: false)
    }

    func clearHistory() {
        saveHistory([], mergeRemote: false)
    }

    private func saveHistory(_ next: [HistoryEntry], mergeRemote: Bool) {
        local.saveHistory(next, updatedAt: now())
        history = next
        if let synced = sync.syncHistory(next, mergeRemote: mergeRemote, preferences: preferences) {
            history = synced
        }
    }

    // MARK: Favourites

    func isFavourite(_ isbn: String) -> Bool {
        let normalized = ISBN.normalize(isbn)
        return !normalized.isEmpty && favourites.contains { $0.isbn == normalized }
    }

    func addFavourite(isbn: String, title: String) {
        guard let next = FavouriteList.adding(isbn: isbn, title: title, to: favourites, now: now()) else {
            return
        }
        saveFavourites(next, mergeRemote: true)
    }

    func removeFavourite(isbn: String) {
        saveFavourites(FavouriteList.removing(isbn: isbn, from: favourites), mergeRemote: false)
    }

    func restoreFavourite(_ favourite: Favourite) {
        saveFavourites(FavouriteList.restoring(favourite, into: favourites), mergeRemote: false)
    }

    func clearFavourites() {
        saveFavourites([], mergeRemote: false)
    }

    private func saveFavourites(_ next: [Favourite], mergeRemote: Bool) {
        local.saveFavourites(next, updatedAt: now())
        favourites = next
        if let synced = sync.syncFavourites(next, mergeRemote: mergeRemote, preferences: preferences) {
            favourites = synced
        }
    }

    // MARK: iCloud

    /// Merges iCloud data into local data. Returns whether iCloud looked empty (it may still be downloading).
    @discardableResult
    func runCloudSync() -> Bool {
        let result = sync.runInitialSync()
        if let next = result.preferences {
            let previous = preferences
            preferences = next
            if next.languagePreference != previous.languagePreference {
                applyLanguage()
            }
        }
        if let next = result.history { history = next }
        if let next = result.favourites { favourites = next }
        return result.pendingRemoteData
    }

    /// Syncs when the app becomes active. The first activation runs the launch sync.
    func becameActive() async {
        guard hasBecomeActive else {
            hasBecomeActive = true
            await runLaunchSync()
            return
        }
        runCloudSync()
    }

    /// The launch sync. iCloud may not have downloaded yet on a fresh install, so retry once.
    func runLaunchSync() async {
        guard runCloudSync(), !retriedPendingRemoteData else {
            return
        }
        retriedPendingRemoteData = true
        try? await Task.sleep(for: .seconds(5))
        runCloudSync()
    }

    // MARK: Reset

    func resetAllData() {
        if preferences.icloudSyncEnabled {
            sync.clearAll()
        }
        let timestamp = now()
        local.savePreferences(.default, updatedAt: timestamp)
        local.saveHistory([], updatedAt: timestamp)
        local.saveFavourites([], updatedAt: timestamp)
        let previous = preferences
        preferences = .default
        history = []
        favourites = []
        if previous.languagePreference != Preferences.default.languagePreference {
            applyLanguage()
        }
        if previous.analyticsEnabled {
            Analytics.setEnabled(false)
        }
    }

    // MARK: API

    func cachedResult(for query: SearchQuery) -> SearchResultData? {
        responseCache[cacheKey(query)]
    }

    func fetchResult(for query: SearchQuery) async throws -> SearchResultData {
        let language = language
        let result: SearchResultData = switch query {
        case .isbn(let isbn): .detail(try await api.lookupISBN(isbn, language: language))
        case .title(let title): .search(try await api.searchByTitle(title, language: language))
        }
        storeResult(result, for: query)
        return result
    }

    /// Keeps the result for `cachedResult(for:)`, dropping the oldest beyond `responseCacheLimit`.
    func storeResult(_ result: SearchResultData, for query: SearchQuery) {
        let key = cacheKey(query)
        responseCacheOrder.removeAll { $0 == key }
        responseCacheOrder.append(key)
        responseCache[key] = result
        while responseCacheOrder.count > Self.responseCacheLimit {
            responseCache[responseCacheOrder.removeFirst()] = nil
        }
    }

    private func cacheKey(_ query: SearchQuery) -> String {
        "\(language.rawValue)|\(query.searchType)|\(query.value)"
    }

    // MARK: Links

    /// Opens an https URL outside the app; shows an alert when it can't be opened.
    func openExternally(_ urlString: String) {
        guard let url = URL(string: urlString), url.scheme?.lowercased() == "https", url.host() != nil else {
            externalLinkFailed = true
            return
        }
        UIApplication.shared.open(url) { [weak self] success in
            if !success {
                self?.externalLinkFailed = true
            }
        }
    }
}
