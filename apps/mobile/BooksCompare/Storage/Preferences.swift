import Foundation

nonisolated enum OpenLinksIn: String, CaseIterable, Sendable {
    case app
    case browser
}

nonisolated enum ThemeMode: String, CaseIterable, Sendable {
    case system
    case light
    case dark
}

nonisolated enum LanguagePreference: String, CaseIterable, Sendable {
    case system
    case en
    case zhTW = "zh-TW"
}

nonisolated enum BookTypePreference: String, CaseIterable, Sendable {
    case physical
    case ebook
}

nonisolated enum SortDirection: String, CaseIterable, Sendable {
    case desc
    case asc
}

/// Mirrors `Preferences` in the former `lib/preferences.ts`, including its JSON shape.
nonisolated struct Preferences: Equatable, Sendable {
    var openLinksIn: OpenLinksIn = .app
    var themeMode: ThemeMode = .system
    var languagePreference: LanguagePreference = .system
    var preferredSources: [BookSourceID] = []
    var preferredBookTypes: [BookTypePreference] = []
    var icloudSyncEnabled = true
    var analyticsEnabled = false
    var favouritesSortDirection: SortDirection = .desc
    var historySortDirection: SortDirection = .desc

    static let `default` = Preferences()

    init() {}

    /// `parsePreferences`: each valid field is kept, anything else falls back to its default.
    init(json: Any?) {
        self.init()
        guard let record = json as? [String: Any] else {
            return
        }
        if let value = (record["openLinksIn"] as? String).flatMap(OpenLinksIn.init) { openLinksIn = value }
        if let value = (record["themeMode"] as? String).flatMap(ThemeMode.init) { themeMode = value }
        if let value = (record["languagePreference"] as? String).flatMap(LanguagePreference.init) { languagePreference = value }
        if let value = Self.parseAll(record["preferredSources"], BookSourceID.init) { preferredSources = value }
        if let value = Self.parseAll(record["preferredBookTypes"], BookTypePreference.init), Set(value).count == value.count {
            preferredBookTypes = value
        }
        if let value = JSON.bool(record["icloudSyncEnabled"]) { icloudSyncEnabled = value }
        if let value = JSON.bool(record["analyticsEnabled"]) { analyticsEnabled = value }
        if let value = (record["favouritesSortDirection"] as? String).flatMap(SortDirection.init) { favouritesSortDirection = value }
        if let value = (record["historySortDirection"] as? String).flatMap(SortDirection.init) { historySortDirection = value }
    }

    /// All elements must be valid, as in the TypeScript validators.
    private static func parseAll<T>(_ value: Any?, _ make: (String) -> T?) -> [T]? {
        guard let array = value as? [Any] else {
            return nil
        }
        let parsed = array.compactMap { ($0 as? String).flatMap(make) }
        return parsed.count == array.count ? parsed : nil
    }

    var jsonObject: [String: Any] {
        [
            "openLinksIn": openLinksIn.rawValue,
            "themeMode": themeMode.rawValue,
            "languagePreference": languagePreference.rawValue,
            "preferredSources": preferredSources.map(\.rawValue),
            "preferredBookTypes": preferredBookTypes.map(\.rawValue),
            "icloudSyncEnabled": icloudSyncEnabled,
            "analyticsEnabled": analyticsEnabled,
            "favouritesSortDirection": favouritesSortDirection.rawValue,
            "historySortDirection": historySortDirection.rawValue,
        ]
    }

    var syncable: SyncablePreferences {
        SyncablePreferences(
            openLinksIn: openLinksIn,
            themeMode: themeMode,
            preferredSources: preferredSources,
            preferredBookTypes: preferredBookTypes,
            favouritesSortDirection: favouritesSortDirection,
            historySortDirection: historySortDirection
        )
    }

    /// Takes the synced fields from `remote` and keeps the device-only ones.
    func applying(_ remote: SyncablePreferences) -> Preferences {
        var next = self
        next.openLinksIn = remote.openLinksIn
        next.themeMode = remote.themeMode
        next.preferredSources = remote.preferredSources
        next.preferredBookTypes = remote.preferredBookTypes
        next.favouritesSortDirection = remote.favouritesSortDirection
        next.historySortDirection = remote.historySortDirection
        return next
    }
}

/// The preferences synced through iCloud (language, analytics and the sync switch stay on device).
nonisolated struct SyncablePreferences: Equatable, Sendable {
    var openLinksIn: OpenLinksIn
    var themeMode: ThemeMode
    var preferredSources: [BookSourceID]
    var preferredBookTypes: [BookTypePreference]
    var favouritesSortDirection: SortDirection
    var historySortDirection: SortDirection

    struct InvalidPayload: Error {}

    /// `parseSyncablePreferences`: lenient per field, but the payload must be an object.
    init(remoteJSON json: Any?) throws {
        guard let record = json as? [String: Any] else {
            throw InvalidPayload()
        }
        openLinksIn = (record["openLinksIn"] as? String) == OpenLinksIn.browser.rawValue ? .browser : .app
        themeMode = (record["themeMode"] as? String).flatMap(ThemeMode.init) ?? .system
        preferredSources = ((record["preferredSources"] as? [Any]) ?? []).compactMap { ($0 as? String).flatMap(BookSourceID.init) }
        var seen = Set<BookTypePreference>()
        preferredBookTypes = ((record["preferredBookTypes"] as? [Any]) ?? [])
            .compactMap { ($0 as? String).flatMap(BookTypePreference.init) }
            .filter { seen.insert($0).inserted }
        favouritesSortDirection = (record["favouritesSortDirection"] as? String).flatMap(SortDirection.init) ?? .desc
        historySortDirection = (record["historySortDirection"] as? String).flatMap(SortDirection.init) ?? .desc
    }

    init(
        openLinksIn: OpenLinksIn,
        themeMode: ThemeMode,
        preferredSources: [BookSourceID],
        preferredBookTypes: [BookTypePreference],
        favouritesSortDirection: SortDirection,
        historySortDirection: SortDirection
    ) {
        self.openLinksIn = openLinksIn
        self.themeMode = themeMode
        self.preferredSources = preferredSources
        self.preferredBookTypes = preferredBookTypes
        self.favouritesSortDirection = favouritesSortDirection
        self.historySortDirection = historySortDirection
    }

    var jsonObject: [String: Any] {
        [
            "openLinksIn": openLinksIn.rawValue,
            "themeMode": themeMode.rawValue,
            "preferredSources": preferredSources.map(\.rawValue),
            "preferredBookTypes": preferredBookTypes.map(\.rawValue),
            "favouritesSortDirection": favouritesSortDirection.rawValue,
            "historySortDirection": historySortDirection.rawValue,
        ]
    }
}
