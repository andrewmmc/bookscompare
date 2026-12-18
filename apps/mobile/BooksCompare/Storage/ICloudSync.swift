import Foundation

/// iCloud key-value sync, ported from the former `lib/icloudSync.ts`. Payloads are
/// `{ schemaVersion, updatedAt, value, deleted }`, where `deleted` holds tombstones (identity →
/// removal time) so a removal on one device is not undone by another device's older copy.
final class ICloudSync {
    static let preferencesKey = "bookscompare:icloud:preferences:v1"
    static let historyKey = "bookscompare:icloud:history:v1"
    static let favouritesKey = "bookscompare:icloud:favourites:v1"

    struct Payload<Value> {
        var schemaVersion: Int
        var updatedAt: Int64
        var value: Value
        var deleted: [String: Int64]
    }

    struct InitialResult {
        var preferences: Preferences?
        var history: [HistoryEntry]?
        var favourites: [Favourite]?
        var pendingRemoteData = false
    }

    let local: LocalStore
    let cloud: KeyValueStoring
    let now: () -> Int64

    init(local: LocalStore, cloud: KeyValueStoring, now: @escaping () -> Int64 = Clock.nowMilliseconds) {
        self.local = local
        self.cloud = cloud
        self.now = now
    }

    // MARK: Identities and merging

    static func historyIdentity(_ entry: HistoryEntry) -> String {
        switch entry {
        case .isbn(let isbn, _, _): "isbn:\(isbn)"
        case .title(let title, _): "title:\(title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())"
        }
    }

    static func favouriteIdentity(_ favourite: Favourite) -> String {
        ISBN.normalize(favourite.isbn)
    }

    static func mergeHistory(local: [HistoryEntry], remote: [HistoryEntry]) -> [HistoryEntry] {
        var order: [String] = []
        var byIdentity: [String: HistoryEntry] = [:]
        for entry in remote + local {
            let key = historyIdentity(entry)
            guard let existing = byIdentity[key] else {
                order.append(key)
                byIdentity[key] = entry
                continue
            }
            if entry.viewedAt > existing.viewedAt {
                byIdentity[key] = entry
            } else if case .isbn(let isbn, nil, let viewedAt) = existing, case .isbn(_, let title?, _) = entry {
                byIdentity[key] = .isbn(isbn: isbn, title: title, viewedAt: viewedAt)
            }
        }
        return Array(HistoryList.sorted(order.compactMap { byIdentity[$0] }).prefix(HistoryList.maxEntries))
    }

    static func mergeFavourites(local: [Favourite], remote: [Favourite]) -> [Favourite] {
        var order: [String] = []
        var byIsbn: [String: Favourite] = [:]
        for favourite in remote + local {
            let isbn = ISBN.normalize(favourite.isbn)
            guard !isbn.isEmpty else { continue }
            var normalized = favourite
            normalized.isbn = isbn
            guard let existing = byIsbn[isbn] else {
                order.append(isbn)
                byIsbn[isbn] = normalized
                continue
            }
            if normalized.addedAt > existing.addedAt {
                byIsbn[isbn] = normalized
            } else if existing.title.isEmpty, !normalized.title.isEmpty {
                byIsbn[isbn]?.title = normalized.title
            }
        }
        return FavouriteList.sorted(order.compactMap { byIsbn[$0] })
    }

    static func applyTombstones<T>(
        _ entries: [T],
        deleted: [String: Int64],
        identity: (T) -> String,
        modifiedAt: (T) -> Int64
    ) -> [T] {
        entries.filter { modifiedAt($0) > (deleted[identity($0)] ?? 0) }
    }

    static func tombstonesForRemoved<T>(
        remote: [T],
        local: [T],
        existing: [String: Int64],
        identity: (T) -> String,
        removedAt: Int64
    ) -> [String: Int64] {
        let localIds = Set(local.map(identity))
        var deleted = existing
        for entry in remote {
            let id = identity(entry)
            if !localIds.contains(id) {
                deleted[id] = max(deleted[id] ?? 0, removedAt)
            }
        }
        return deleted
    }

    // MARK: Payloads

    func readPayload<Value>(_ key: String, parse: (Any?) throws -> Value) -> Payload<Value>? {
        guard let record = JSON.parse(cloud.string(forKey: key)) as? [String: Any],
              let schemaVersion = JSON.number(record["schemaVersion"]).map(Int.init), schemaVersion == 1 || schemaVersion == 2,
              let updatedAt = JSON.timestamp(record["updatedAt"]),
              let value = try? parse(record["value"])
        else {
            return nil
        }
        var deleted: [String: Int64] = [:]
        if schemaVersion == 2, let raw = record["deleted"] as? [String: Any] {
            for (identity, removedAt) in raw {
                if let removedAt = JSON.timestamp(removedAt) { deleted[identity] = removedAt }
            }
        }
        return Payload(schemaVersion: schemaVersion, updatedAt: updatedAt, value: value, deleted: deleted)
    }

    func writePayload(_ key: String, updatedAt: Int64, value: Any, deleted: [String: Int64] = [:]) {
        let payload: [String: Any] = ["schemaVersion": 2, "updatedAt": updatedAt, "value": value, "deleted": deleted]
        cloud.setString(JSON.stringify(payload), forKey: key)
    }

    // MARK: Sync after local changes

    func syncPreferences(_ preferences: Preferences) {
        guard preferences.icloudSyncEnabled else { return }
        let updatedAt = local.preferencesUpdatedAt()
        writePayload(Self.preferencesKey, updatedAt: updatedAt == 0 ? now() : updatedAt, value: preferences.syncable.jsonObject)
    }

    /// Pushes `history` to iCloud. With `mergeRemote`, remote entries are merged in; without it, remote
    /// entries missing locally are tombstoned (they were removed here). Returns the synced list.
    func syncHistory(_ history: [HistoryEntry], mergeRemote: Bool, preferences: Preferences) -> [HistoryEntry]? {
        guard preferences.icloudSyncEnabled else { return nil }
        let remote = readPayload(Self.historyKey, parse: HistoryList.parse)
        let updatedAt = now()
        let deleted = if let remote, !mergeRemote {
            Self.tombstonesForRemoved(
                remote: remote.value, local: history, existing: remote.deleted, identity: Self.historyIdentity, removedAt: updatedAt
            )
        } else {
            remote?.deleted ?? [:]
        }
        var next = history
        if let remote {
            next = Self.applyTombstones(
                Self.mergeHistory(local: history, remote: remote.value), deleted: deleted,
                identity: Self.historyIdentity, modifiedAt: \.viewedAt
            )
            if next != history {
                local.saveHistory(next, updatedAt: updatedAt)
            }
        }
        writePayload(Self.historyKey, updatedAt: updatedAt, value: HistoryList.jsonArray(next), deleted: deleted)
        return next
    }

    func syncFavourites(_ favourites: [Favourite], mergeRemote: Bool, preferences: Preferences) -> [Favourite]? {
        guard preferences.icloudSyncEnabled else { return nil }
        let remote = readPayload(Self.favouritesKey, parse: FavouriteList.parse)
        let updatedAt = now()
        let deleted = if let remote, !mergeRemote {
            Self.tombstonesForRemoved(
                remote: remote.value, local: favourites, existing: remote.deleted, identity: Self.favouriteIdentity, removedAt: updatedAt
            )
        } else {
            remote?.deleted ?? [:]
        }
        var next = favourites
        if let remote {
            next = Self.applyTombstones(
                Self.mergeFavourites(local: favourites, remote: remote.value), deleted: deleted,
                identity: Self.favouriteIdentity, modifiedAt: \.addedAt
            )
            if next != favourites {
                local.saveFavourites(next, updatedAt: updatedAt)
            }
        }
        writePayload(Self.favouritesKey, updatedAt: updatedAt, value: FavouriteList.jsonArray(next), deleted: deleted)
        return next
    }

    func clearAll() {
        for key in [Self.preferencesKey, Self.historyKey, Self.favouritesKey] {
            cloud.setString(nil, forKey: key)
        }
    }

    // MARK: Launch / foreground sync

    func runInitialSync() -> InitialResult {
        let preferences = local.loadPreferences()
        guard preferences.icloudSyncEnabled else {
            return InitialResult()
        }

        var result = InitialResult()
        let localPreferencesUpdatedAt = local.preferencesUpdatedAt()
        let remotePreferences = readPayload(Self.preferencesKey, parse: SyncablePreferences.init(remoteJSON:))
        let localHistory = local.loadHistory()
        let localHistoryUpdatedAt = local.historyUpdatedAt()
        let remoteHistory = readPayload(Self.historyKey, parse: HistoryList.parse)
        let localFavourites = local.loadFavourites()
        let localFavouritesUpdatedAt = local.favouritesUpdatedAt()
        let remoteFavourites = readPayload(Self.favouritesKey, parse: FavouriteList.parse)

        if let remotePreferences {
            let nextPreferences = remotePreferences.updatedAt > localPreferencesUpdatedAt
                ? preferences.applying(remotePreferences.value)
                : preferences
            let nextUpdatedAt = max(localPreferencesUpdatedAt, remotePreferences.updatedAt, now())
            if nextPreferences != preferences {
                local.savePreferences(nextPreferences, updatedAt: nextUpdatedAt)
                result.preferences = nextPreferences
            }
            writePayload(Self.preferencesKey, updatedAt: nextUpdatedAt, value: nextPreferences.syncable.jsonObject)
        } else if localPreferencesUpdatedAt > 0 || preferences.syncable != Preferences.default.syncable {
            writePayload(
                Self.preferencesKey,
                updatedAt: localPreferencesUpdatedAt == 0 ? now() : localPreferencesUpdatedAt,
                value: preferences.syncable.jsonObject
            )
        } else {
            result.pendingRemoteData = true
        }

        if let remoteHistory {
            let nextHistory: [HistoryEntry] = if remoteHistory.schemaVersion == 1, remoteHistory.updatedAt != localHistoryUpdatedAt {
                remoteHistory.updatedAt > localHistoryUpdatedAt ? remoteHistory.value : localHistory
            } else {
                Self.applyTombstones(
                    Self.mergeHistory(local: localHistory, remote: remoteHistory.value), deleted: remoteHistory.deleted,
                    identity: Self.historyIdentity, modifiedAt: \.viewedAt
                )
            }
            let nextUpdatedAt = max(localHistoryUpdatedAt, remoteHistory.updatedAt)
            if nextHistory != localHistory {
                local.saveHistory(nextHistory, updatedAt: nextUpdatedAt)
            }
            result.history = nextHistory
            writePayload(Self.historyKey, updatedAt: nextUpdatedAt, value: HistoryList.jsonArray(nextHistory), deleted: remoteHistory.deleted)
        } else {
            result.history = localHistory
            if localHistory.isEmpty {
                result.pendingRemoteData = true
            } else {
                writePayload(Self.historyKey, updatedAt: now(), value: HistoryList.jsonArray(localHistory))
            }
        }

        if let remoteFavourites {
            let nextFavourites: [Favourite] = if remoteFavourites.schemaVersion == 1, remoteFavourites.updatedAt != localFavouritesUpdatedAt {
                remoteFavourites.updatedAt > localFavouritesUpdatedAt ? remoteFavourites.value : localFavourites
            } else {
                Self.applyTombstones(
                    Self.mergeFavourites(local: localFavourites, remote: remoteFavourites.value), deleted: remoteFavourites.deleted,
                    identity: Self.favouriteIdentity, modifiedAt: \.addedAt
                )
            }
            let nextUpdatedAt = max(localFavouritesUpdatedAt, remoteFavourites.updatedAt)
            if nextFavourites != localFavourites {
                local.saveFavourites(nextFavourites, updatedAt: nextUpdatedAt)
            }
            result.favourites = nextFavourites
            writePayload(
                Self.favouritesKey, updatedAt: nextUpdatedAt, value: FavouriteList.jsonArray(nextFavourites),
                deleted: remoteFavourites.deleted
            )
        } else {
            result.favourites = localFavourites
            if localFavourites.isEmpty {
                result.pendingRemoteData = true
            } else {
                writePayload(Self.favouritesKey, updatedAt: now(), value: FavouriteList.jsonArray(localFavourites))
            }
        }

        return result
    }
}
