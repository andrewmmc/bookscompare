import Foundation

/// ISBN helpers, mirroring `normalizeIsbn`, `isValidIsbn` and `canonicalizeIsbn` in `@bookscompare/contracts`.
nonisolated enum ISBN {
    /// Trims the input, removes whitespace and hyphens, and uppercases it (for a trailing `X`).
    static func normalize(_ input: String) -> String {
        String(input.trimmingCharacters(in: .whitespacesAndNewlines)
            .unicodeScalars
            .filter { !CharacterSet.whitespacesAndNewlines.contains($0) && $0 != "-" }
            .map(Character.init))
            .uppercased()
    }

    static func isValid(_ input: String) -> Bool {
        let isbn = normalize(input)
        return isValidISBN13(isbn) || isValidISBN10(isbn)
    }

    /// Returns a valid ISBN in its canonical ISBN-13 representation.
    static func canonicalize(_ input: String) -> String? {
        let isbn = normalize(input)
        if isValidISBN13(isbn) {
            return isbn
        }
        guard isValidISBN10(isbn) else {
            return nil
        }
        let firstTwelve = "978" + isbn.prefix(9)
        return firstTwelve + String(checkDigit13(digits(firstTwelve)))
    }

    private static func digits(_ value: some StringProtocol) -> [Int] {
        value.compactMap(\.wholeNumberValue)
    }

    private static func isAsciiDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    private static func checkDigit13(_ firstTwelve: [Int]) -> Int {
        let sum = firstTwelve.enumerated().reduce(0) { $0 + ($1.offset.isMultiple(of: 2) ? 1 : 3) * $1.element }
        return (10 - sum % 10) % 10
    }

    private static func isValidISBN13(_ isbn: String) -> Bool {
        guard isbn.count == 13, isbn.allSatisfy(isAsciiDigit) else {
            return false
        }
        let values = digits(isbn)
        return checkDigit13(Array(values.prefix(12))) == values[12]
    }

    private static func isValidISBN10(_ isbn: String) -> Bool {
        guard isbn.count == 10,
              isbn.prefix(9).allSatisfy(isAsciiDigit),
              let last = isbn.last, isAsciiDigit(last) || last == "X"
        else {
            return false
        }
        let values = digits(isbn.prefix(9))
        var sum = values.enumerated().reduce(0) { $0 + (10 - $1.offset) * $1.element }
        sum += last == "X" ? 10 : (last.wholeNumberValue ?? 0)
        return sum % 11 == 0
    }
}
