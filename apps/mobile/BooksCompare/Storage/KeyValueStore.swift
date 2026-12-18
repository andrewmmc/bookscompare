import Foundation

/// String key-value storage. Values are JSON strings, as they were in AsyncStorage.
protocol KeyValueStoring: AnyObject {
    func string(forKey key: String) -> String?
    func setString(_ value: String?, forKey key: String)
}

final class UserDefaultsStore: KeyValueStoring {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func string(forKey key: String) -> String? {
        defaults.string(forKey: key)
    }

    func setString(_ value: String?, forKey key: String) {
        defaults.set(value, forKey: key)
    }
}

final class InMemoryKeyValueStore: KeyValueStoring {
    var values: [String: String]

    init(_ values: [String: String] = [:]) {
        self.values = values
    }

    func string(forKey key: String) -> String? {
        values[key]
    }

    func setString(_ value: String?, forKey key: String) {
        values[key] = value
    }
}

/// The iCloud key-value store. Keys and payloads match the React Native app's
/// `expo-icloud-storage` module, so data syncs across app versions.
final class UbiquitousKeyValueStore: KeyValueStoring {
    private let store: NSUbiquitousKeyValueStore

    init(store: NSUbiquitousKeyValueStore = .default) {
        self.store = store
    }

    func string(forKey key: String) -> String? {
        store.string(forKey: key)
    }

    func setString(_ value: String?, forKey key: String) {
        if let value {
            store.set(value, forKey: key)
        } else {
            store.removeObject(forKey: key)
        }
        store.synchronize()
    }
}

/// JSON helpers that keep JavaScript's loose-typing checks (`typeof value === 'number'`, …).
nonisolated enum JSON {
    static func parse(_ string: String?) -> Any? {
        guard let data = string?.data(using: .utf8) else {
            return nil
        }
        return try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    static func stringify(_ value: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .sortedKeys]) else {
            return "null"
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// A finite JSON number (booleans excluded, unlike `as? Double`).
    static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
            return nil
        }
        let double = number.doubleValue
        return double.isFinite ? double : nil
    }

    /// A millisecond timestamp, as written by `Date.now()`.
    static func timestamp(_ value: Any?) -> Int64? {
        number(value).flatMap { abs($0) < 9e15 ? Int64($0) : nil }
    }

    static func bool(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
            return nil
        }
        return number.boolValue
    }
}

nonisolated enum Clock {
    static func nowMilliseconds() -> Int64 {
        Int64((Date().timeIntervalSince1970 * 1000).rounded())
    }
}

nonisolated extension Array {
    /// Stable sort, like `Array.prototype.sort`.
    func stableSorted(by areInIncreasingOrder: (Element, Element) -> Bool) -> [Element] {
        enumerated().sorted { lhs, rhs in
            if areInIncreasingOrder(lhs.element, rhs.element) { return true }
            if areInIncreasingOrder(rhs.element, lhs.element) { return false }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }
}
