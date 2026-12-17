import Foundation

/// Qué palabras existen y qué se sugiere para las que no.
public protocol Lexicon: Sendable {
    func isKnown(_ word: String, language: String) -> Bool
    /// Sugerencias en español, en el orden del sistema.
    func guesses(_ word: String) -> [String]
}
