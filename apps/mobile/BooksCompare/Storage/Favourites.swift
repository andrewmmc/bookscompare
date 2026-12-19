import Foundation

/// A saved book. JSON matches the former `lib/favourites.ts`.
nonisolated struct Favourite: Hashable, Identifiable, Sendable {
    var isbn: String
    var title: String
    var addedAt: Int64

    var id: String { isbn }

    init(isbn: String, title: String, addedAt: Int64) {
        self.isbn = isbn
        self.title = title
        self.addedAt = addedAt
    }

    init?(json: Any) {
        guard let record = json as? [String: Any],
              let isbn = record["isbn"] as? String,
              let title = record["title"] as? String,
              let addedAt = JSON.timestamp(record["addedAt"])
        else {
            return nil
        }
        self.init(isbn: isbn, title: title, addedAt: addedAt)
    }

    var jsonObject: [String: Any] {
        ["isbn": isbn, "title": title, "addedAt": addedAt]
    }
}

nonisolated enum FavouriteList {
    /// `parseFavourites`: keeps valid entries, newest first.
    static func parse(_ json: Any?) -> [Favourite] {
        guard let array = json as? [Any] else {
            return []
        }
        return sorted(array.compactMap(Favourite.init(json:)))
    }

    static func sorted(_ favourites: [Favourite]) -> [Favourite] {
        favourites.stableSorted { $0.addedAt > $1.addedAt }
    }

    static func jsonArray(_ favourites: [Favourite]) -> [[String: Any]] {
        favourites.map(\.jsonObject)
    }

    /// Returns `nil` when the ISBN or title is empty.
    static func adding(isbn rawIsbn: String, title rawTitle: String, to current: [Favourite], now: Int64) -> [Favourite]? {
        let isbn = ISBN.normalize(rawIsbn)
        let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isbn.isEmpty, !title.isEmpty else {
            return nil
        }
        return [Favourite(isbn: isbn, title: title, addedAt: now)] + current.filter { $0.isbn != isbn }
    }

    static func removing(isbn: String, from current: [Favourite]) -> [Favourite] {
        let normalized = ISBN.normalize(isbn)
        return current.filter { $0.isbn != normalized }
    }

    static func restoring(_ favourite: Favourite, into current: [Favourite]) -> [Favourite] {
        sorted([favourite] + current.filter { $0.isbn != favourite.isbn })
    }
}
