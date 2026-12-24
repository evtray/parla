import AppKit
import ParlaCore

/// El corrector de macOS (`NSSpellChecker`), en el Mac y sin red. Se usa solo
/// desde el hilo principal.
final class SystemLexicon: Lexicon, @unchecked Sendable {
    init() {}

    func isKnown(_ word: String, language: String) -> Bool {
        MainActor.assumeIsolated {
            NSSpellChecker.shared.checkSpelling(
                of: word, startingAt: 0, language: language, wrap: false,
                inSpellDocumentWithTag: 0, wordCount: nil
            ).location == NSNotFound
        }
    }

    func guesses(_ word: String) -> [String] {
        MainActor.assumeIsolated {
            NSSpellChecker.shared.guesses(
                forWordRange: NSRange(location: 0, length: (word as NSString).length),
                in: word, language: "es", inSpellDocumentWithTag: 0
            ) ?? []
        }
    }
}
