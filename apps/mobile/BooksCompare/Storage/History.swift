import Foundation

/// A search or scan in the history list. JSON matches the former `lib/history.ts`.
nonisolated enum HistoryEntry: Hashable, Identifiable, Sendable {
    case isbn(isbn: String, title: String?, viewedAt: Int64)
    case title(title: String, viewedAt: Int64)

    /// `getHistoryEntryId`.
    var id: String {
        switch self {
        case .isbn(let isbn, _, _): "isbn:\(isbn)"
        case .title(let title, _): "title:\(title)"
        }
    }

    var viewedAt: Int64 {
        switch self {
        case .isbn(_, _, let viewedAt), .title(_, let viewedAt): viewedAt
        }
    }

    var query: SearchQuery {
        switch self {
        case .isbn(let isbn, _, _): .isbn(isbn)
        case .title(let title, _): .title(title)
        }
    }

    var typeName: String { query.searchType }

    init?(json: Any) {
        guard let record = json as? [String: Any], let viewedAt = JSON.timestamp(record["viewedAt"]) else {
            return nil
        }
        switch record["type"] as? String {
        case "isbn":
            guard let isbn = record["isbn"] as? String else { return nil }
            let title = record["title"]
            guard title == nil || title is String else { return nil }
            self = .isbn(isbn: isbn, title: title as? String, viewedAt: viewedAt)
        case "title":
            guard let title = record["title"] as? String else { return nil }
            self = .title(title: title, viewedAt: viewedAt)
        default:
            return nil
        }
    }

    var jsonObject: [String: Any] {
        switch self {
        case .isbn(let isbn, let title, let viewedAt):
            var object: [String: Any] = ["type": "isbn", "isbn": isbn, "viewedAt": viewedAt]
            if let title { object["title"] = title }
            return object
        case .title(let title, let viewedAt):
            return ["type": "title", "title": title, "viewedAt": viewedAt]
        }
    }
}

nonisolated enum HistoryInput: Sendable {
    case isbn(String, title: String?)
    case title(String)
}

/// List operations from the former `lib/history.ts`.
nonisolated enum HistoryList {
    static let maxEntries = 20

    /// `parseHistory`: keeps valid entries, newest first.
    static func parse(_ json: Any?) -> [HistoryEntry] {
        guard let array = json as? [Any] else {
            return []
        }
        return sorted(array.compactMap(HistoryEntry.init(json:)))
    }

    static func sorted(_ entries: [HistoryEntry]) -> [HistoryEntry] {
        entries.stableSorted { $0.viewedAt > $1.viewedAt }
    }

    static func jsonArray(_ entries: [HistoryEntry]) -> [[String: Any]] {
        entries.map(\.jsonObject)
    }

    /// Adds the entry at the top, replacing an earlier one for the same query. Returns `nil` for empty input.
    static func adding(_ input: HistoryInput, to current: [HistoryEntry], now: Int64) -> [HistoryEntry]? {
        let entry: HistoryEntry
        switch input {
        case .isbn(let rawIsbn, let rawTitle):
            let isbn = ISBN.normalize(rawIsbn)
            guard !isbn.isEmpty else { return nil }
            let existingTitle = current.lazy.compactMap { item -> String? in
                if case .isbn(isbn, let title, _) = item { return title }
                return nil
            }.first
            let trimmed = rawTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
            let title = trimmed?.isEmpty == false ? trimmed : existingTitle
            entry = .isbn(isbn: isbn, title: title?.isEmpty == false ? title : nil, viewedAt: now)
        case .title(let rawTitle):
            let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return nil }
            entry = .title(title: title, viewedAt: now)
        }
        let filtered = current.filter { $0.id != entry.id }
        return Array(([entry] + filtered).prefix(maxEntries))
    }

    static func removing(_ entry: HistoryEntry, from current: [HistoryEntry]) -> [HistoryEntry] {
        current.filter { $0.id != entry.id }
    }

    static func restoring(_ entry: HistoryEntry, into current: [HistoryEntry]) -> [HistoryEntry] {
        Array(sorted([entry] + current.filter { $0.id != entry.id }).prefix(maxEntries))
    }
}
