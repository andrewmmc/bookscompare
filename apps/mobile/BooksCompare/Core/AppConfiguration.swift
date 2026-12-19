import Foundation

/// Build-time settings from `Config/App.xcconfig`, exposed through Info.plist.
nonisolated enum AppConfiguration {
    static var apiBaseURL: URL {
        guard let value = infoString("BooksCompareAPIBaseURL"), let url = URL(string: value), url.scheme != nil else {
            return APIClient.defaultBaseURL
        }
        return url
    }

    static var postHogKey: String? {
        infoString("BooksComparePostHogKey")
    }

    static var postHogHost: String? {
        infoString("BooksComparePostHogHost")
    }

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    static var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    }

    private static func infoString(_ key: String) -> String? {
        let value = (Bundle.main.object(forInfoDictionaryKey: key) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.isEmpty == false ? value : nil
    }
}
