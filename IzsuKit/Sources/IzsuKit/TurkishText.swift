import Foundation

public enum TurkishText {
    public static let locale = Locale(identifier: "tr_TR")

    /// Search and matching key: lower-cased with Turkish rules, without diacritics or punctuation.
    /// "İÇMELER", "içmeler" and "Icmeler" all fold to "icmeler".
    public static func fold(_ text: String) -> String {
        let map: [Character: Character] = [
            "ı": "i", "ç": "c", "ğ": "g", "ö": "o", "ş": "s", "ü": "u", "â": "a", "î": "i", "û": "u",
        ]
        let lowered = text.precomposedStringWithCanonicalMapping.lowercased(with: locale)
        return String(lowered.map { map[$0] ?? $0 }.filter { $0.isLetter || $0.isNumber })
    }

    /// "HACI İSA" → "Hacı İsa"
    public static func titleCase(_ text: String) -> String {
        var result = ""
        var startOfWord = true
        for character in text.lowercased(with: locale) {
            result += startOfWord ? String(character).uppercased(with: locale) : String(character)
            startOfWord = !(character.isLetter || character.isNumber || character == "'" || character == "’")
        }
        return result
    }
}
