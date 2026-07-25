import Foundation

enum RecordNormalization {
    private static let locale = Locale(identifier: "en_US_POSIX")

    static func displayText(_ input: String) -> String {
        input
            .split(whereSeparator: \Character.isWhitespace)
            .joined(separator: " ")
    }

    static func key(_ input: String) -> String {
        displayText(input)
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: locale
            )
            .lowercased(with: locale)
            .precomposedStringWithCanonicalMapping
    }
}
