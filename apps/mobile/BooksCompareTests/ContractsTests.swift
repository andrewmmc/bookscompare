import Foundation
import Testing
@testable import BooksCompare

struct ContractsTests {
    private let validDetail = """
    {
      "query": { "isbn": "9781402894626" },
      "book": {
        "id": "b1", "isbn": "9781402894626", "title": "Book", "authors": ["A"], "publisher": "P",
        "publicationDate": "2024-02-29", "imageUrl": "", "summary": "",
        "offers": [{
          "sourceId": "kingstone", "sourceName": "金石堂", "sourceProductId": "k1", "isbn": "9781402894626",
          "title": "Book", "productType": "書籍", "authors": [], "publisher": "P", "summary": "",
          "price": 280, "currency": "TWD", "priceText": "NT$280", "discountRate": 79,
          "url": "https://www.kingstone.com.tw/k1", "imageUrl": "https://img.example.com/k1.jpg", "badges": []
        }]
      },
      "sources": [{ "id": "kingstone", "name": "金石堂", "status": "ready" }],
      "meta": { "liveScraping": true, "requestedAt": "2026-08-12T00:00:00.000Z" }
    }
    """

    private func decodeDetail(_ json: String) throws -> BookDetailResponse {
        try JSONDecoder().decode(BookDetailResponse.self, from: Data(json.utf8))
    }

    @Test func acceptsAValidDetailResponse() throws {
        let response = try decodeDetail(validDetail)
        #expect(response.isValid)
        #expect(response.book?.offers.first?.sourceId == .kingstone)
    }

    @Test func rejectsSemanticallyInvalidResponseFields() throws {
        let replacements = [
            ("\"2026-08-12T00:00:00.000Z\"", "\"not-a-date\""),
            ("\"2024-02-29\"", "\"2023-02-29\""),
            ("\"isbn\": \"9781402894626\", \"title\"", "\"isbn\": \"9781402894627\", \"title\""),
        ]
        for (original, replacement) in replacements {
            let json = validDetail.replacingOccurrences(of: original, with: replacement)
            #expect(json != validDetail, "replacement \(replacement) did not apply")
            let response = try? decodeDetail(json)
            #expect(response?.isValid != true, "expected \(replacement) to be rejected")
        }
    }

    @Test func dropsOffersThatBreakTheContract() throws {
        let replacements = [
            ("\"https://www.kingstone.com.tw/k1\"", "\"http://www.kingstone.com.tw/k1\""),
            ("\"TWD\"", "\"USD\""),
            ("\"price\": 280", "\"price\": -1"),
            ("\"price\": 280", "\"price\": \"280\""),
            ("\"sourceId\": \"kingstone\"", "\"sourceId\": \"amazon\""),
            ("\"isbn\": \"9781402894626\",\n      \"title\"", "\"isbn\": \"9781402894627\",\n      \"title\""),
        ]
        for (original, replacement) in replacements {
            let json = validDetail.replacingOccurrences(of: original, with: replacement)
            #expect(json != validDetail, "replacement \(replacement) did not apply")
            let response = try decodeDetail(json)
            #expect(response.isValid, "expected \(replacement) to keep the response")
            #expect(response.book?.offers.isEmpty == true, "expected \(replacement) to drop the offer")
        }
    }

    @Test func ignoresSourcesThisVersionDoesNotKnow() throws {
        let json = validDetail.replacingOccurrences(
            of: "\"sources\": [",
            with: "\"sources\": [{ \"id\": \"amazon\", \"name\": \"Amazon\", \"status\": \"ready\" }, "
        )
        let response = try decodeDetail(json)
        #expect(response.isValid)
        #expect(response.sources.map(\.id) == [.kingstone])
    }

    @Test func decodesTitleSearchResponses() throws {
        let json = """
        { "query": { "title": "哈利波特" }, "books": [], "sources": [],
          "meta": { "liveScraping": false, "requestedAt": "2026-08-12T00:00:00Z" } }
        """
        let response = try JSONDecoder().decode(SearchResponse.self, from: Data(json.utf8))
        #expect(response.isValid)
        let withInvalidBook = json.replacingOccurrences(
            of: "\"books\": []",
            with: #""books": [{ "id": "x", "isbn": "123", "title": "T", "authors": [], "imageUrl": "", "summary": "", "offers": [] }]"#
        )
        #expect(try JSONDecoder().decode(SearchResponse.self, from: Data(withInvalidBook.utf8)).books.isEmpty)
        #expect((try? JSONDecoder().decode(SearchResponse.self, from: Data(#"{"query":{"title":"Book"},"books":"x"}"#.utf8))) == nil)
    }
}

struct APIClientTests {
    @Test func encodesLikeEncodeURIComponent() {
        #expect(APIClient.encodeURIComponent("哈利波特 & magic") == "%E5%93%88%E5%88%A9%E6%B3%A2%E7%89%B9%20%26%20magic")
        #expect(APIClient.encodeURIComponent("a-b_c.d!e~f*g'h(i)") == "a-b_c.d!e~f*g'h(i)")
    }

    @Test func buildsRequestsWithLanguageAndBaseURL() {
        let client = APIClient(baseURL: URL(string: "https://api.example.com/")!)
        let request = client.makeRequest(path: "/isbn/9781402894626", language: .en)
        #expect(request.url?.absoluteString == "https://api.example.com/isbn/9781402894626")
        #expect(request.value(forHTTPHeaderField: "Accept-Language") == "en")
        #expect(client.makeRequest(path: "/health", language: .zhTW).value(forHTTPHeaderField: "Accept-Language") == "zh-TW")
    }
}
