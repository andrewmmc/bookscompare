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

/// The offers for one book: the whole ISBN result, or one book of a title search.
nonisolated struct OfferGroup: Hashable, Sendable {
    var id: String
    /// The book title, shown above the offers of a title search.
    var title: String?
    var offers: [BookOffer]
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

    /// Title search results stay grouped by book, in the API's relevance order.
    var offerGroups: [OfferGroup] {
        switch self {
        case .detail(let response):
            [OfferGroup(id: response.book?.id ?? "", offers: response.book?.offers ?? [])]
        case .search(let response):
            response.books.enumerated().map { index, book in
                OfferGroup(id: "\(index):\(book.id)", title: book.title, offers: book.offers)
            }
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

    /// Filters and sorts the offers of each group, dropping groups left without offers.
    static func groups(_ groups: [OfferGroup], preferences: Preferences, mode: ResultSortMode) -> [OfferGroup] {
        groups.compactMap { group in
            let filtered = filter(
                group.offers,
                preferredSources: preferences.preferredSources,
                preferredBookTypes: preferences.preferredBookTypes
            )
            guard !filtered.isEmpty else { return nil }
            var result = group
            result.offers = sort(filtered, mode: mode, preferredSources: preferences.preferredSources)
            return result
        }
    }

    static func allSourcesErrored(_ sources: [SourceState]) -> Bool {
        !sources.isEmpty && sources.allSatisfy { $0.status == .error }
    }
}
