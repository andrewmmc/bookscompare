import Foundation

// Swift mirror of the public API types in `packages/contracts/src/index.ts`. Decoding plus
// `isValid` applies the same checks as `isSearchResponse` / `isBookDetailResponse`, except that
// offers, books and sources this version can't use (such as a store added later, or an offer
// that breaks the contract) are dropped instead of rejecting the whole response.

nonisolated enum BookSourceID: String, Codable, CaseIterable, Hashable, Sendable {
    case booksComTw = "books-com-tw"
    case kingstone
    case cite
    case eslite

    var displayName: String {
        switch self {
        case .booksComTw: "博客來"
        case .kingstone: "金石堂"
        case .cite: "城邦讀書花園"
        case .eslite: "誠品線上"
        }
    }
}

nonisolated enum SourceStatus: String, Codable, Sendable {
    case disabled
    case ready
    case error
}

nonisolated struct BookOffer: Codable, Hashable, Sendable {
    var sourceId: BookSourceID
    var sourceName: String
    var sourceProductId: String
    var isbn: String?
    var title: String
    var productType: String
    var authors: [String]
    var publisher: String
    var publicationDate: String?
    var summary: String
    var price: Double
    var currency: String
    var priceText: String
    var discountRate: Double?
    var url: String
    var imageUrl: String
    var previewUrl: String?
    var badges: [String]
}

nonisolated struct SourceState: Codable, Hashable, Sendable {
    var id: BookSourceID
    var name: String
    var status: SourceStatus
    var message: String?
}

nonisolated struct BookDetail: Codable, Hashable, Sendable {
    var id: String
    var isbn: String?
    var title: String
    var authors: [String]
    var publisher: String?
    var publicationDate: String?
    var imageUrl: String
    var summary: String
    var offers: [BookOffer]
}

nonisolated extension BookDetail {
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        isbn = try container.decodeIfPresent(String.self, forKey: .isbn)
        title = try container.decode(String.self, forKey: .title)
        authors = try container.decode([String].self, forKey: .authors)
        publisher = try container.decodeIfPresent(String.self, forKey: .publisher)
        publicationDate = try container.decodeIfPresent(String.self, forKey: .publicationDate)
        imageUrl = try container.decode(String.self, forKey: .imageUrl)
        summary = try container.decode(String.self, forKey: .summary)
        offers = try container.decodeLossyArray(BookOffer.self, forKey: .offers).filter(\.isValid)
    }
}

nonisolated struct ResponseMeta: Codable, Hashable, Sendable {
    var liveScraping: Bool
    var requestedAt: String
    var message: String?
}

nonisolated struct SearchResponse: Codable, Hashable, Sendable {
    struct Query: Codable, Hashable, Sendable {
        var title: String
    }

    var query: Query
    var books: [BookDetail]
    var sources: [SourceState]
    var meta: ResponseMeta
}

nonisolated extension SearchResponse {
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        query = try container.decode(Query.self, forKey: .query)
        books = try container.decodeLossyArray(BookDetail.self, forKey: .books).filter(\.isValid)
        sources = try container.decodeLossyArray(SourceState.self, forKey: .sources)
        meta = try container.decode(ResponseMeta.self, forKey: .meta)
    }
}

nonisolated struct BookDetailResponse: Codable, Hashable, Sendable {
    /// Either `{ isbn }` or `{ title, author? }`.
    struct Query: Codable, Hashable, Sendable {
        var isbn: String?
        var title: String?
        var author: String?
    }

    var query: Query
    var book: BookDetail?
    var sources: [SourceState]
    var meta: ResponseMeta
}

nonisolated extension BookDetailResponse {
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        query = try container.decode(Query.self, forKey: .query)
        book = try container.decodeIfPresent(BookDetail.self, forKey: .book)
        sources = try container.decodeLossyArray(SourceState.self, forKey: .sources)
        meta = try container.decode(ResponseMeta.self, forKey: .meta)
    }
}

nonisolated struct APIErrorResponse: Codable, Sendable {
    struct Body: Codable, Sendable {
        var code: String
        var message: String
    }

    var error: Body
}

/// Decodes each element on its own so that one element this version can't decode is skipped.
nonisolated private struct LossyElement<Element: Decodable>: Decodable {
    var value: Element?

    init(from decoder: any Decoder) throws {
        value = try? Element(from: decoder)
    }
}

nonisolated extension KeyedDecodingContainer {
    func decodeLossyArray<Element: Decodable>(_ type: Element.Type, forKey key: Key) throws -> [Element] {
        try decode([LossyElement<Element>].self, forKey: key).compactMap(\.value)
    }
}

/// A decoded response that can check the semantic rules the TypeScript validators enforce.
nonisolated protocol ValidatedResponse: Decodable, Sendable {
    var isValid: Bool { get }
}

nonisolated enum ContractValidation {
    static func isHTTPSURL(_ value: String) -> Bool {
        guard let url = URL(string: value), let host = url.host(), !host.isEmpty else {
            return false
        }
        return url.scheme?.lowercased() == "https"
    }

    static func isOptionalImageURL(_ value: String) -> Bool {
        value.isEmpty || isHTTPSURL(value)
    }

    /// `YYYY-MM-DD` that is a real calendar date.
    static func isISODate(_ value: String) -> Bool {
        guard value.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil else {
            return false
        }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        return formatter.date(from: value) != nil
    }

    static func isTimestamp(_ value: String) -> Bool {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return withFraction.date(from: value) != nil || ISO8601DateFormatter().date(from: value) != nil
    }

    static func isOptionalValidISBN(_ value: String?) -> Bool {
        value.map(ISBN.isValid) ?? true
    }
}

nonisolated extension BookOffer {
    var isValid: Bool {
        ContractValidation.isOptionalValidISBN(isbn)
            && (publicationDate.map(ContractValidation.isISODate) ?? true)
            && price.isFinite && price >= 0
            && currency == "TWD"
            && (discountRate?.isFinite ?? true)
            && ContractValidation.isHTTPSURL(url)
            && ContractValidation.isOptionalImageURL(imageUrl)
            && (previewUrl.map(ContractValidation.isHTTPSURL) ?? true)
    }

    var isEbook: Bool {
        productType.contains("電子書") || title.contains("電子書")
    }
}

nonisolated extension BookDetail {
    var isValid: Bool {
        ContractValidation.isOptionalValidISBN(isbn)
            && (publicationDate.map(ContractValidation.isISODate) ?? true)
            && ContractValidation.isOptionalImageURL(imageUrl)
            && offers.allSatisfy(\.isValid)
    }
}

nonisolated extension ResponseMeta {
    var isValid: Bool {
        ContractValidation.isTimestamp(requestedAt)
    }
}

nonisolated extension SearchResponse: ValidatedResponse {
    var isValid: Bool {
        books.allSatisfy(\.isValid) && meta.isValid
    }
}

nonisolated extension BookDetailResponse: ValidatedResponse {
    var isValid: Bool {
        (query.isbn != nil || query.title != nil) && (book?.isValid ?? true) && meta.isValid
    }
}
