import Testing
@testable import BooksCompare

struct ISBNTests {
    @Test func normalizesWhitespaceHyphensAndCase() {
        #expect(ISBN.normalize(" 978-986-175-526-7 ") == "9789861755267")
        #expect(ISBN.normalize("0-8044-2957-x") == "080442957X")
    }

    @Test(arguments: ["9789861755267", "978-1-4028-9462-6", "0-8044-2957-X", "080442957x"])
    func acceptsValidISBNs(_ isbn: String) {
        #expect(ISBN.isValid(isbn))
    }

    @Test(arguments: ["", "9789861755268", "123", "978986175526X", "080442957Y", "９７８９８６１７５５２６７"])
    func rejectsInvalidISBNs(_ isbn: String) {
        #expect(!ISBN.isValid(isbn))
    }

    @Test func canonicalizesISBN10ToISBN13() {
        #expect(ISBN.canonicalize("0-8044-2957-X") == "9780804429573")
        #expect(ISBN.canonicalize("9789861755267") == "9789861755267")
        #expect(ISBN.canonicalize("nope") == nil)
    }
}
