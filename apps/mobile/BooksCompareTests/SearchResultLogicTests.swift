import Testing
@testable import BooksCompare

struct SearchResultLogicTests {
    @Test func detectsEbooksFromProductTypeOrTitle() {
        #expect(makeOffer(productType: "電子書").isEbook)
        #expect(makeOffer(title: "書名（電子書）").isEbook)
        #expect(!makeOffer().isEbook)
    }

    @Test func filtersByPreferredStoresAndBookTypes() {
        let offers = [
            makeOffer(sourceId: .booksComTw, productId: "a"),
            makeOffer(sourceId: .kingstone, productId: "b", productType: "電子書"),
            makeOffer(sourceId: .eslite, productId: "c"),
        ]
        #expect(SearchResultLogic.filter(offers, preferredSources: [], preferredBookTypes: []).count == 3)
        #expect(SearchResultLogic.filter(offers, preferredSources: [.kingstone, .eslite], preferredBookTypes: []).map(\.sourceProductId) == ["b", "c"])
        #expect(SearchResultLogic.filter(offers, preferredSources: [], preferredBookTypes: [.ebook]).map(\.sourceProductId) == ["b"])
        #expect(SearchResultLogic.filter(offers, preferredSources: [.kingstone], preferredBookTypes: [.physical]).isEmpty)
    }

    @Test func sortsByPriceStorePreferenceAndBookType() {
        let offers = [
            makeOffer(sourceId: .eslite, productId: "e", price: 300),
            makeOffer(sourceId: .booksComTw, productId: "b", productType: "電子書", price: 200),
            makeOffer(sourceId: .kingstone, productId: "k", price: 100),
            makeOffer(sourceId: .cite, productId: "c", price: 200),
        ]
        func ids(_ mode: ResultSortMode, _ preferred: [BookSourceID] = []) -> [String] {
            SearchResultLogic.sort(offers, mode: mode, preferredSources: preferred).map(\.sourceProductId)
        }
        #expect(ids(.price) == ["k", "b", "c", "e"])
        #expect(ids(.store) == ["b", "k", "c", "e"])
        #expect(ids(.store, [.eslite]) == ["e", "b", "k", "c"])
        #expect(ids(.physical) == ["k", "c", "e", "b"])
        #expect(ids(.ebook) == ["b", "k", "c", "e"])
    }

    @Test func reportsWhenEverySourceErrored() {
        let error = SourceState(id: .cite, name: "Cite", status: .error)
        let ready = SourceState(id: .eslite, name: "Eslite", status: .ready)
        #expect(!SearchResultLogic.allSourcesErrored([]))
        #expect(SearchResultLogic.allSourcesErrored([error]))
        #expect(!SearchResultLogic.allSourcesErrored([error, ready]))
    }
}
