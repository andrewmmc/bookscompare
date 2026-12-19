import Foundation
@testable import BooksCompare

/// A clock tests can move forward.
final class TestClock {
    var now: Int64

    init(_ now: Int64 = 1_000) {
        self.now = now
    }

    func callAsFunction() -> Int64 {
        now
    }
}

func makeOffer(
    sourceId: BookSourceID = .booksComTw,
    productId: String = "p1",
    title: String = "Book",
    productType: String = "書籍",
    price: Double = 100,
    isbn: String? = nil
) -> BookOffer {
    BookOffer(
        sourceId: sourceId,
        sourceName: sourceId.displayName,
        sourceProductId: productId,
        isbn: isbn,
        title: title,
        productType: productType,
        authors: [],
        publisher: "Publisher",
        publicationDate: nil,
        summary: "",
        price: price,
        currency: "TWD",
        priceText: "\(price)",
        discountRate: nil,
        url: "https://example.com/\(productId)",
        imageUrl: "",
        previewUrl: nil,
        badges: []
    )
}
