import Foundation

/// What a search result screen shows: an ISBN lookup or a title search.
nonisolated enum SearchQuery: Hashable, Sendable {
    case isbn(String)
    case title(String)

    var value: String {
        switch self {
        case .isbn(let isbn): isbn
        case .title(let title): title
        }
    }

    var searchType: String {
        switch self {
        case .isbn: "isbn"
        case .title: "title"
        }
    }
}

nonisolated enum SearchResultData: Hashable, Sendable {
    case detail(BookDetailResponse)
    case search(SearchResponse)

    var offers: [BookOffer] {
        switch self {
        case .detail(let response): response.book?.offers ?? []
        case .search(let response): response.books.flatMap(\.offers)
        }
    }

    var sources: [SourceState] {
        switch self {
        case .detail(let response): response.sources
        case .search(let response): response.sources
        }
    }

    var liveScraping: Bool {
        switch self {
        case .detail(let response): response.meta.liveScraping
        case .search(let response): response.meta.liveScraping
        }
    }

    /// Title recorded in history for an ISBN lookup.
    var bookTitle: String {
        guard case .detail(let response) = self, let book = response.book else {
            return ""
        }
        return book.title.isEmpty ? (book.offers.first?.title ?? "") : book.title
    }
}

nonisolated enum ResultSortMode: String, CaseIterable, Hashable, Sendable {
    case price
    case store
    case physical
    case ebook
}

/// Filtering and sorting for search results, ported from `searchResultUtils.ts`.
nonisolated enum SearchResultLogic {
    static func matchesBookType(_ offer: BookOffer, preferred: [BookTypePreference]) -> Bool {
        preferred.isEmpty || preferred.contains(offer.isEbook ? .ebook : .physical)
    }

    static func filter(
        _ offers: [BookOffer],
        preferredSources: [BookSourceID],
        preferredBookTypes: [BookTypePreference]
    ) -> [BookOffer] {
        let sources = Set(preferredSources)
        return offers.filter {
            (sources.isEmpty || sources.contains($0.sourceId)) && matchesBookType($0, preferred: preferredBookTypes)
        }
    }

    static func sourceRank(_ sourceId: BookSourceID, preferredSources: [BookSourceID]) -> Int {
        if let index = preferredSources.firstIndex(of: sourceId) {
            return index
        }
        let defaultOrder = BookSourceID.allCases
        return preferredSources.count + (defaultOrder.firstIndex(of: sourceId) ?? defaultOrder.count)
    }

    static func sort(_ offers: [BookOffer], mode: ResultSortMode, preferredSources: [BookSourceID]) -> [BookOffer] {
        func rank(_ offer: BookOffer) -> Int {
            switch mode {
            case .price: 0
            case .store: sourceRank(offer.sourceId, preferredSources: preferredSources)
            case .physical: offer.isEbook ? 1 : 0
            case .ebook: offer.isEbook ? 0 : 1
            }
        }
        // Stable, like Array.prototype.sort: ties keep their API order.
        return offers.enumerated().sorted { lhs, rhs in
            let (lr, rr) = (rank(lhs.element), rank(rhs.element))
            if lr != rr { return lr < rr }
            if lhs.element.price != rhs.element.price { return lhs.element.price < rhs.element.price }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }

    static func allSourcesErrored(_ sources: [SourceState]) -> Bool {
        !sources.isEmpty && sources.allSatisfy { $0.status == .error }
    }
}
