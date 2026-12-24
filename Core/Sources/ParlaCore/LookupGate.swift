import Foundation
import NaturalLanguage

/// Lo que se decide en el Mac antes de gastar una petición.
public enum LookupGate {
    /// Más que esto ya no es una duda, es un texto: para eso está la captura.
    public static let maxCharacters = 600

    public enum Verdict: Equatable, Sendable {
        case ok(String)
        case empty
        case tooLong
        case spanish
    }

    public static func check(_ selection: String) -> Verdict {
        let text = selection.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return .empty }
        guard text.count <= maxCharacters else { return .tooLong }
        return isClearlySpanish(text) ? .spanish : .ok(text)
    }

    /// Palabras muy comunes del inglés que no existen en español. Con una de
    /// ellas la frase es mezclada, y el detector no lo ve: a «the deadline es
    /// mañana» le da 0,97 de español.
    private static let englishOnly: Set<String> = [
        "the", "and", "is", "are", "was", "were", "be", "to", "of", "for", "with", "from", "this",
        "that", "it", "you", "your", "we", "they", "will", "not", "on", "in", "at", "if",
    ]

    /// Solo desde tres palabras y con mucha seguridad: «actual» y «once»
    /// existen en los dos idiomas, y una frase mezclada la explica Claude.
    private static func isClearlySpanish(_ text: String) -> Bool {
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
        guard words.count >= 3, englishOnly.isDisjoint(with: words) else { return false }
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.english, .spanish]
        recognizer.processString(text)
        return (recognizer.languageHypotheses(withMaximum: 2)[.spanish] ?? 0) >= 0.8
    }
}
