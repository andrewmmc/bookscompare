import Foundation
import Testing
@testable import BooksCompare

struct HistoryTests {
    @Test func addsEntriesNewestFirstAndDedupes() throws {
        var history = try #require(HistoryList.adding(.isbn("978-986-175-526-7", title: "Book"), to: [], now: 1))
        history = try #require(HistoryList.adding(.title(" Harry "), to: history, now: 2))
        history = try #require(HistoryList.adding(.isbn("9789861755267", title: nil), to: history, now: 3))
        #expect(history == [
            .isbn(isbn: "9789861755267", title: "Book", viewedAt: 3),
            .title(title: "Harry", viewedAt: 2),
        ])
        history = try #require(HistoryList.adding(.isbn("9789861755267", title: "New"), to: history, now: 4))
        #expect(history.first == .isbn(isbn: "9789861755267", title: "New", viewedAt: 4))
    }

    @Test func ignoresEmptyInputAndCapsLength() throws {
        #expect(HistoryList.adding(.title("   "), to: [], now: 1) == nil)
        #expect(HistoryList.adding(.isbn(" - ", title: nil), to: [], now: 1) == nil)
        var history: [HistoryEntry] = []
        for index in 0..<(HistoryList.maxEntries + 5) {
            history = try #require(HistoryList.adding(.title("Book \(index)"), to: history, now: Int64(index)))
        }
        #expect(history.count == HistoryList.maxEntries)
        #expect(history.first == .title(title: "Book 24", viewedAt: 24))
        #expect(history.last == .title(title: "Book 5", viewedAt: 5))
    }

    @Test func removesAndRestoresInOrder() {
        let entries: [HistoryEntry] = [.title(title: "C", viewedAt: 3), .title(title: "B", viewedAt: 2), .title(title: "A", viewedAt: 1)]
        let removed = HistoryList.removing(entries[1], from: entries)
        #expect(removed.map(\.id) == ["title:C", "title:A"])
        #expect(HistoryList.restoring(entries[1], into: removed) == entries)
    }

    @Test func parsesStoredJSONAndDropsMalformedEntries() {
        let json = JSON.parse("""
        [{"type":"title","title":"Old","viewedAt":1},
         {"type":"isbn","isbn":"9789861755267","title":"New","viewedAt":2},
         {"type":"isbn","isbn":"x","title":5,"viewedAt":3},
         {"type":"title","title":"Bool","viewedAt":true},
         {"type":"other","viewedAt":4}, "junk"]
        """)
        #expect(HistoryList.parse(json) == [
            .isbn(isbn: "9789861755267", title: "New", viewedAt: 2),
            .title(title: "Old", viewedAt: 1),
        ])
        #expect(HistoryList.parse(JSON.parse("{not json")) == [])
    }
}

struct FavouriteTests {
    @Test func addsRemovesAndRestores() throws {
        let added = try #require(FavouriteList.adding(isbn: "978-986-175-526-7", title: " Book ", to: [], now: 5))
        #expect(added == [Favourite(isbn: "9789861755267", title: "Book", addedAt: 5)])
        #expect(FavouriteList.adding(isbn: "9789861755267", title: "  ", to: added, now: 6) == nil)
        let removed = FavouriteList.removing(isbn: "978-9861755267", from: added)
        #expect(removed.isEmpty)
        #expect(FavouriteList.restoring(added[0], into: removed) == added)
    }
}

struct PreferencesTests {
    @Test func fallsBackPerFieldForInvalidValues() {
        let preferences = Preferences(json: JSON.parse("""
        {"openLinksIn":"browser","themeMode":"neon","preferredSources":["kingstone","amazon"],
         "preferredBookTypes":["ebook"],"icloudSyncEnabled":false,"analyticsEnabled":1,"languagePreference":"en"}
        """))
        #expect(preferences.openLinksIn == .browser)
        #expect(preferences.themeMode == .system)
        #expect(preferences.preferredSources == [])
        #expect(preferences.preferredBookTypes == [.ebook])
        #expect(preferences.icloudSyncEnabled == false)
        #expect(preferences.analyticsEnabled == false)
        #expect(preferences.languagePreference == .en)
        #expect(Preferences(json: "nope") == .default)
        #expect(Preferences(json: JSON.parse(#"{"preferredBookTypes":["ebook","ebook"]}"#)).preferredBookTypes == [])
    }

    @Test func roundTripsThroughLocalStore() {
        let store = LocalStore(storage: InMemoryKeyValueStore())
        var preferences = Preferences.default
        preferences.preferredSources = [.eslite, .cite]
        preferences.themeMode = .dark
        store.savePreferences(preferences, updatedAt: 42)
        #expect(store.loadPreferences() == preferences)
        #expect(store.preferencesUpdatedAt() == 42)
    }

    @Test func resolvesTheAppLanguage() {
        #expect(SupportedLocale.resolve(preferredLanguages: ["fr-FR", "en-GB"]) == .en)
        #expect(SupportedLocale.resolve(preferredLanguages: ["zh-Hant-HK"]) == .zhTW)
        #expect(SupportedLocale.resolve(preferredLanguages: ["ja-JP"]) == .zhTW)
        #expect(SupportedLocale.resolve(.en, preferredLanguages: ["zh-TW"]) == .en)
    }
}

struct LegacyStorageMigrationTests {
    @Test func copiesInlineAndFileBackedAsyncStorageValues() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let largeHistory = #"[{"type":"title","title":"Big","viewedAt":1}]"#
        let manifest: [String: Any] = [
            LocalStore.preferencesKey: #"{"themeMode":"dark"}"#,
            LocalStore.historyKey: NSNull(),
            "unrelated": "x",
        ]
        try JSONSerialization.data(withJSONObject: manifest).write(to: directory.appending(path: "manifest.json"))
        try Data(largeHistory.utf8).write(to: directory.appending(path: LegacyStorageMigration.md5Hex(LocalStore.historyKey)))

        let flags = try #require(UserDefaults(suiteName: "migration-\(UUID().uuidString)"))
        let storage = InMemoryKeyValueStore([LocalStore.favouritesKey: "[]"])
        let migrated = LegacyStorageMigration.migrateIfNeeded(into: storage, flags: flags, directories: [directory])

        #expect(Set(migrated) == [LocalStore.preferencesKey, LocalStore.historyKey])
        #expect(LocalStore(storage: storage).loadPreferences().themeMode == .dark)
        #expect(LocalStore(storage: storage).loadHistory() == [.title(title: "Big", viewedAt: 1)])
        #expect(storage.values["unrelated"] == nil)
        #expect(LegacyStorageMigration.migrateIfNeeded(into: InMemoryKeyValueStore(), flags: flags, directories: [directory]).isEmpty)
    }

    @Test func hashesKeysLikeRCTMD5Hash() {
        #expect(LegacyStorageMigration.md5Hex("bookscompare:history:v1").count == 32)
        #expect(LegacyStorageMigration.md5Hex("") == "d41d8cd98f00b204e9800998ecf8427e")
    }
}
