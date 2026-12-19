import CryptoKit
import Foundation

/// Copies the React Native app's AsyncStorage data into `KeyValueStoring` on the first launch of the
/// native app, so an App Store update keeps the user's settings, history and favourites.
///
/// AsyncStorage keeps `Application Support/<bundle id>/RCTAsyncLocalStorage_V1/manifest.json`, a map of
/// keys to values. Values over 1 KB are `null` in the manifest and live in a file named by the MD5 hash
/// of the key.
enum LegacyStorageMigration {
    static let completedKey = "bookscompare:native-migration-completed:v1"

    static func storageDirectories(fileManager: FileManager = .default, bundleIdentifier: String) -> [URL] {
        let applicationSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
        return [
            applicationSupport?.appending(path: bundleIdentifier).appending(path: "RCTAsyncLocalStorage_V1"),
            documents?.appending(path: "RCTAsyncLocalStorage_V1"),
        ].compactMap(\.self)
    }

    /// Returns the keys that were copied.
    @discardableResult
    static func migrateIfNeeded(
        into storage: KeyValueStoring,
        flags: UserDefaults = .standard,
        directories: [URL],
        keys: [String] = LocalStore.allKeys
    ) -> [String] {
        guard !flags.bool(forKey: completedKey) else {
            return []
        }
        defer { flags.set(true, forKey: completedKey) }

        for directory in directories {
            guard let manifest = readManifest(in: directory) else { continue }
            var migrated: [String] = []
            for key in keys where storage.string(forKey: key) == nil {
                guard let value = value(for: key, manifest: manifest, directory: directory) else { continue }
                storage.setString(value, forKey: key)
                migrated.append(key)
            }
            return migrated
        }
        return []
    }

    private static func readManifest(in directory: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: directory.appending(path: "manifest.json")) else {
            return nil
        }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func value(for key: String, manifest: [String: Any], directory: URL) -> String? {
        guard let entry = manifest[key] else {
            return nil
        }
        if let inline = entry as? String {
            return inline
        }
        guard entry is NSNull else {
            return nil
        }
        return try? String(contentsOf: directory.appending(path: md5Hex(key)), encoding: .utf8)
    }

    static func md5Hex(_ value: String) -> String {
        Insecure.MD5.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
