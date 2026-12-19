import Foundation
import Testing
@testable import BooksCompare

struct ICloudSyncTests {
    let storage = InMemoryKeyValueStore()
    let cloud = InMemoryKeyValueStore()
    let clock = TestClock(1_000)

    var local: LocalStore { LocalStore(storage: storage) }
    var sync: ICloudSync { ICloudSync(local: local, cloud: cloud, now: clock.callAsFunction) }

    private func cloudPayload(_ key: String) -> [String: Any]? {
        JSON.parse(cloud.string(forKey: key)) as? [String: Any]
    }

    @Test func mergesHistoryByIdentityKeepingNewestAndTitles() {
        let local: [HistoryEntry] = [
            .isbn(isbn: "9786264560092", title: "Local title", viewedAt: 200),
            .title(title: "  TypeScript  ", viewedAt: 100),
        ]
        let remote: [HistoryEntry] = [
            .isbn(isbn: "9786264560092", title: nil, viewedAt: 300),
            .title(title: "typescript", viewedAt: 250),
            .title(title: "React Native", viewedAt: 150),
        ]
        #expect(ICloudSync.mergeHistory(local: local, remote: remote) == [
            .isbn(isbn: "9786264560092", title: "Local title", viewedAt: 300),
            .title(title: "typescript", viewedAt: 250),
            .title(title: "React Native", viewedAt: 150),
        ])
    }

    @Test func mergesFavouritesByNormalizedISBN() {
        let merged = ICloudSync.mergeFavourites(
            local: [
                Favourite(isbn: "978-626-456-009-2", title: "Local newer", addedAt: 300),
                Favourite(isbn: "9789865254483", title: "Local only", addedAt: 100),
            ],
            remote: [
                Favourite(isbn: "9786264560092", title: "Remote older", addedAt: 200),
                Favourite(isbn: "9786267468296", title: "Remote only", addedAt: 250),
            ]
        )
        #expect(merged == [
            Favourite(isbn: "9786264560092", title: "Local newer", addedAt: 300),
            Favourite(isbn: "9786267468296", title: "Remote only", addedAt: 250),
            Favourite(isbn: "9789865254483", title: "Local only", addedAt: 100),
        ])
    }

    @Test func keepsANewerSchemaV1RemoteClearAuthoritative() {
        local.saveHistory([.title(title: "Deleted history", viewedAt: 100)], updatedAt: 100)
        local.saveFavourites([Favourite(isbn: "9786264560092", title: "Deleted", addedAt: 100)], updatedAt: 100)
        let clear = JSON.stringify(["schemaVersion": 1, "updatedAt": 200, "value": [Any]()] as [String: Any])
        cloud.setString(clear, forKey: ICloudSync.historyKey)
        cloud.setString(clear, forKey: ICloudSync.favouritesKey)

        let result = sync.runInitialSync()
        #expect(result.history == [])
        #expect(result.favourites == [])
        #expect(local.loadHistory().isEmpty)
        #expect(cloudPayload(ICloudSync.historyKey)?["schemaVersion"] as? Int == 2)
    }

    @Test func uploadsLocalDataWhenICloudIsEmptyAndReportsPendingOtherwise() {
        let empty = sync.runInitialSync()
        #expect(empty.pendingRemoteData)
        #expect(cloud.values.isEmpty)

        local.saveHistory([.title(title: "Local", viewedAt: 5)], updatedAt: 5)
        _ = sync.runInitialSync()
        let payload = cloudPayload(ICloudSync.historyKey)
        #expect(HistoryList.parse(payload?["value"]) == [.title(title: "Local", viewedAt: 5)])
    }

    @Test func appliesNewerRemotePreferencesButKeepsDeviceOnlySettings() throws {
        var preferences = Preferences.default
        preferences.languagePreference = .en
        preferences.analyticsEnabled = true
        local.savePreferences(preferences, updatedAt: 100)
        let remote: [String: Any] = [
            "schemaVersion": 2, "updatedAt": 500, "deleted": [String: Any](),
            "value": ["openLinksIn": "browser", "themeMode": "dark", "preferredSources": ["eslite", "bogus"], "preferredBookTypes": ["ebook", "ebook"]],
        ]
        cloud.setString(JSON.stringify(remote), forKey: ICloudSync.preferencesKey)

        let result = sync.runInitialSync()
        let next = try #require(result.preferences)
        #expect(next.openLinksIn == .browser)
        #expect(next.themeMode == .dark)
        #expect(next.preferredSources == [.eslite])
        #expect(next.preferredBookTypes == [.ebook])
        #expect(next.languagePreference == .en)
        #expect(next.analyticsEnabled)
        #expect(local.loadPreferences() == next)
    }

    @Test func tombstonesRemovalsSoOtherDevicesDoNotResurrectThem() {
        let entry = HistoryEntry.title(title: "Gone", viewedAt: 100)
        let keep = HistoryEntry.title(title: "Keep", viewedAt: 50)
        cloud.setString(
            JSON.stringify(["schemaVersion": 2, "updatedAt": 100, "value": HistoryList.jsonArray([entry, keep]), "deleted": [String: Any]()] as [String: Any]),
            forKey: ICloudSync.historyKey
        )
        clock.now = 2_000
        let synced = sync.syncHistory([keep], mergeRemote: false, preferences: .default)
        #expect(synced == [keep])
        let deleted = cloudPayload(ICloudSync.historyKey)?["deleted"] as? [String: Any]
        #expect(JSON.timestamp(deleted?["title:gone"]) == 2_000)

        // Another device that still has the entry merges with the tombstone and drops it.
        let otherStorage = InMemoryKeyValueStore()
        let otherLocal = LocalStore(storage: otherStorage)
        otherLocal.saveHistory([entry, keep], updatedAt: 100)
        let result = ICloudSync(local: otherLocal, cloud: cloud, now: { 3_000 }).runInitialSync()
        #expect(result.history == [keep])
    }

    @Test func mergesRemoteEntriesWhenAdding() {
        let remoteEntry = HistoryEntry.title(title: "Remote", viewedAt: 10)
        cloud.setString(
            JSON.stringify(["schemaVersion": 2, "updatedAt": 10, "value": HistoryList.jsonArray([remoteEntry]), "deleted": [String: Any]()] as [String: Any]),
            forKey: ICloudSync.historyKey
        )
        let added = HistoryEntry.title(title: "Added", viewedAt: 20)
        let synced = sync.syncHistory([added], mergeRemote: true, preferences: .default)
        #expect(synced == [added, remoteEntry])
        #expect(local.loadHistory() == [added, remoteEntry])
    }

    @Test func skipsSyncWhenDisabled() {
        var preferences = Preferences.default
        preferences.icloudSyncEnabled = false
        #expect(sync.syncHistory([], mergeRemote: true, preferences: preferences) == nil)
        local.savePreferences(preferences, updatedAt: 1)
        #expect(sync.runInitialSync().history == nil)
        #expect(cloud.values.isEmpty)
    }
}

struct AppModelTests {
    @Test func limitsTheResponseCacheToTheNewestResults() {
        let app = AppModel(local: LocalStore(storage: InMemoryKeyValueStore()), cloud: InMemoryKeyValueStore())
        func result(_ title: String) -> SearchResultData {
            .search(SearchResponse(
                query: .init(title: title),
                books: [],
                sources: [],
                meta: ResponseMeta(liveScraping: true, requestedAt: "2026-08-12T00:00:00Z")
            ))
        }
        let limit = AppModel.responseCacheLimit

        for index in 0...limit {
            app.storeResult(result("\(index)"), for: .title("\(index)"))
        }
        #expect(app.cachedResult(for: .title("0")) == nil)
        #expect(app.cachedResult(for: .title("1")) == result("1"))

        // Storing a result again makes it the newest, so the next eviction skips it.
        app.storeResult(result("1"), for: .title("1"))
        app.storeResult(result("new"), for: .title("new"))
        #expect(app.cachedResult(for: .title("1")) != nil)
        #expect(app.cachedResult(for: .title("2")) == nil)
        #expect(app.cachedResult(for: .title("\(limit)")) != nil)
    }

    @Test func favouritesAndHistoryPersistAndSync() {
        let storage = InMemoryKeyValueStore()
        let cloud = InMemoryKeyValueStore()
        let clock = TestClock(10)
        let app = AppModel(local: LocalStore(storage: storage), cloud: cloud, now: clock.callAsFunction)

        app.addFavourite(isbn: "978-986-175-526-7", title: "Book")
        #expect(app.isFavourite("9789861755267"))
        app.addHistory(.title("Swift"))
        #expect(app.history == [.title(title: "Swift", viewedAt: 10)])
        #expect(cloud.values[ICloudSync.favouritesKey] != nil)

        let reloaded = AppModel(local: LocalStore(storage: storage), cloud: cloud)
        #expect(reloaded.favourites.map(\.isbn) == ["9789861755267"])

        app.resetAllData()
        #expect(app.favourites.isEmpty && app.history.isEmpty)
        #expect(cloud.values.isEmpty)
    }
}

struct RouterTests {
    @Test func handlesDeepLinks() {
        let router = Router()
        router.handle(URL(string: "bookscompare:///?isbn=978-986-175-526-7")!)
        #expect(router.homePath == [.searchResult(.isbn("9789861755267"))])

        router.handle(URL(string: "bookscompare:///?title=Swift&pageTitle=Store&pageUrl=https://www.books.com.tw/products/b")!)
        #expect(router.homePath == [.searchResult(.title("Swift")), .webPage(WebPage(title: "Store", url: "https://www.books.com.tw/products/b", showsShare: true))])

        for pageUrl in ["https://example.com/b", "https://books.com.tw.example.com/b", "http://www.eslite.com/b"] {
            router.handle(URL(string: "bookscompare:///?title=Swift&pageTitle=Store&pageUrl=\(pageUrl)")!)
            #expect(router.homePath == [.searchResult(.title("Swift"))], "expected \(pageUrl) to be ignored")
        }

        router.handle(URL(string: "bookscompare:///history")!)
        #expect(router.selectedTab == .search)
        #expect(router.homePath == [.history])

        router.handle(URL(string: "bookscompare:///about")!)
        #expect(router.selectedTab == .about)
    }

    @Test func movesResultsBetweenStackAndSplitPanes() {
        let router = Router()
        let page = WebPage(title: "Store", url: "https://example.com", showsShare: true)
        router.homePath = [.searchResult(.isbn("9789861755267")), .webPage(page)]
        router.setHomeSplit(true)
        #expect(router.homePath.isEmpty)
        #expect(router.splitSelection == .isbn("9789861755267"))
        #expect(router.splitPage == page)
        #expect(router.isbnText == "9789861755267")

        router.setHomeSplit(false)
        #expect(router.homePath == [.searchResult(.isbn("9789861755267")), .webPage(page)])
    }

    @Test func scannerReplacesItselfWithTheResult() {
        let router = Router()
        router.homePath = [.scanner]
        router.showResult(.isbn("9789861755267"), replacingTop: true)
        #expect(router.homePath == [.searchResult(.isbn("9789861755267"))])
    }
}

struct WebNavigationPolicyTests {
    @Test func keepsSameOriginAndFramesInAppAndOpensOtherSitesOutside() {
        let origin = WebNavigationPolicy.secureOrigin(of: "https://www.books.com.tw/products/1")
        #expect(origin == "https://www.books.com.tw")
        #expect(WebNavigationPolicy.decide(requestURL: "https://www.books.com.tw/x", initialOrigin: origin, isMainFrame: true) == .allow)
        #expect(WebNavigationPolicy.decide(requestURL: "about:blank", initialOrigin: origin, isMainFrame: true) == .allow)
        #expect(WebNavigationPolicy.decide(requestURL: "https://www.youtube.com/embed/1", initialOrigin: origin, isMainFrame: false) == .allow)
        #expect(WebNavigationPolicy.decide(requestURL: "https://other.example.com", initialOrigin: origin, isMainFrame: true) == .openExternally)
        #expect(WebNavigationPolicy.decide(requestURL: "http://insecure.example.com", initialOrigin: origin, isMainFrame: true) == .cancel)
        #expect(WebNavigationPolicy.secureOrigin(of: "http://example.com") == nil)
    }
}

struct LocalizationTests {
    @Test func everyKeyExistsInBothLanguages() throws {
        func keys(_ lproj: String) throws -> Set<String> {
            let url = try #require(Bundle(for: AppModel.self).url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: lproj))
            let dictionary = try #require(NSDictionary(contentsOf: url) as? [String: String])
            return Set(dictionary.keys)
        }
        let english = try keys("en")
        let chinese = try keys("zh-Hant")
        #expect(!english.isEmpty)
        #expect(english == chinese)
    }
}
