import Foundation

nonisolated struct APIError: LocalizedError, Sendable {
    var status: Int
    var body: String?
    var code: String?
    var responseMessage: String?

    var errorDescription: String? {
        responseMessage ?? "API request failed with status \(status)"
    }

    static let invalidResponse = APIError(status: 502, responseMessage: "API returned an invalid response")
}

/// Thin client for the BooksCompare Worker API.
nonisolated struct APIClient: Sendable {
    static let defaultBaseURL = URL(string: "https://bookscompare-api.mmc.dev")!
    static let requestTimeout: TimeInterval = 15

    var baseURL: URL
    var session: URLSession

    init(baseURL: URL = AppConfiguration.apiBaseURL, session: URLSession = APIClient.makeSession()) {
        self.baseURL = baseURL
        self.session = session
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = requestTimeout
        configuration.timeoutIntervalForResource = requestTimeout
        configuration.requestCachePolicy = .useProtocolCachePolicy
        return URLSession(configuration: configuration)
    }

    func lookupISBN(_ isbn: String, language: SupportedLocale) async throws -> BookDetailResponse {
        try await get("/isbn/\(Self.encodeURIComponent(isbn))", language: language)
    }

    func searchByTitle(_ title: String, language: SupportedLocale) async throws -> SearchResponse {
        try await get("/search?q=\(Self.encodeURIComponent(title))", language: language)
    }

    func makeRequest(path: String, language: SupportedLocale) -> URLRequest {
        let base = baseURL.absoluteString.hasSuffix("/") ? String(baseURL.absoluteString.dropLast()) : baseURL.absoluteString
        var request = URLRequest(url: URL(string: base + path)!)
        request.setValue(language.acceptLanguage, forHTTPHeaderField: "Accept-Language")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    func get<Response: ValidatedResponse>(_ path: String, language: SupportedLocale) async throws -> Response {
        let (data, response) = try await session.data(for: makeRequest(path: path, language: language))
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let body = String(data: data, encoding: .utf8)
            let apiError = try? JSONDecoder().decode(APIErrorResponse.self, from: data)
            throw APIError(status: status, body: body, code: apiError?.error.code, responseMessage: apiError?.error.message)
        }
        guard let decoded = try? JSONDecoder().decode(Response.self, from: data), decoded.isValid else {
            throw APIError.invalidResponse
        }
        return decoded
    }

    /// Matches JavaScript's `encodeURIComponent`.
    static func encodeURIComponent(_ value: String) -> String {
        var allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        allowed.insert(charactersIn: "-_.!~*'()")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
