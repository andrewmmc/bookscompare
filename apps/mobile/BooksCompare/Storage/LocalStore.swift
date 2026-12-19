import Foundation

/// On-device storage for preferences, history and favourites, using the AsyncStorage keys and
/// JSON values of the React Native app.
final class LocalStore {
    static let preferencesKey = "bookscompare:preferences:v1"
    static let preferencesUpdatedAtKey = "bookscompare:preferences-updated-at:v1"
    static let historyKey = "bookscompare:history:v1"
    static let historyUpdatedAtKey = "bookscompare:history-updated-at:v1"
    static let favouritesKey = "bookscompare:favourites:v1"
    static let favouritesUpdatedAtKey = "bookscompare:favourites-updated-at:v1"

    static let allKeys = [
        preferencesKey, preferencesUpdatedAtKey, historyKey, historyUpdatedAtKey, favouritesKey, favouritesUpdatedAtKey,
    ]

    let storage: KeyValueStoring

    init(storage: KeyValueStoring) {
        self.storage = storage
    }

    func loadPreferences() -> Preferences {
        guard let raw = storage.string(forKey: Self.preferencesKey), let json = JSON.parse(raw) else {
            return .default
        }
        return Preferences(json: json)
    }

    func savePreferences(_ preferences: Preferences, updatedAt: Int64) {
        storage.setString(JSON.stringify(preferences.jsonObject), forKey: Self.preferencesKey)
        storage.setString(String(updatedAt), forKey: Self.preferencesUpdatedAtKey)
    }

    func preferencesUpdatedAt() -> Int64 {
        timestamp(Self.preferencesUpdatedAtKey)
    }

    func loadHistory() -> [HistoryEntry] {
        HistoryList.parse(JSON.parse(storage.string(forKey: Self.historyKey)))
    }

    func saveHistory(_ history: [HistoryEntry], updatedAt: Int64) {
        storage.setString(JSON.stringify(HistoryList.jsonArray(history)), forKey: Self.historyKey)
        storage.setString(String(updatedAt), forKey: Self.historyUpdatedAtKey)
    }

    func historyUpdatedAt() -> Int64 {
        timestamp(Self.historyUpdatedAtKey)
    }

    func loadFavourites() -> [Favourite] {
        FavouriteList.parse(JSON.parse(storage.string(forKey: Self.favouritesKey)))
    }

    func saveFavourites(_ favourites: [Favourite], updatedAt: Int64) {
        storage.setString(JSON.stringify(FavouriteList.jsonArray(favourites)), forKey: Self.favouritesKey)
        storage.setString(String(updatedAt), forKey: Self.favouritesUpdatedAtKey)
    }

    func favouritesUpdatedAt() -> Int64 {
        timestamp(Self.favouritesUpdatedAtKey)
    }

    private func timestamp(_ key: String) -> Int64 {
        JSON.timestamp(JSON.parse(storage.string(forKey: key))) ?? 0
    }
}
