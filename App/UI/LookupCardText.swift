import Foundation
import ParlaCore

/// Los textos de la tarjeta de consulta, aparte de la vista para probarlos.
enum LookupCardText {
    /// «Pasado simple → «fue / iba»».
    static func tense(_ verb: LookupVerb) -> String {
        guard !verb.spanishTense.isEmpty else { return verb.tense }
        return [verb.tense, "«\(verb.spanishTense)»"].filter { !$0.isEmpty }.joined(separator: " → ")
    }

    static func forms(_ verb: LookupVerb) -> String {
        verb.forms.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// «went → go (ir)». `unit` es lo consultado, si es el propio verbo.
    static func verbTitle(_ verb: LookupVerb, of unit: String?) -> String {
        let base = verb.spanish.isEmpty ? verb.base : "\(verb.base) (\(verb.spanish))"
        guard let unit, unit.caseInsensitiveCompare(verb.base) != .orderedSame else { return base }
        return "\(unit) → \(base)"
    }

    struct Word: Equatable {
        /// Como está en la oración, con su puntuación.
        let shown: String
        /// Lo que se consulta al pulsarla; vacío si es un signo suelto.
        let word: String
    }

    static func words(in sentence: String) -> [Word] {
        sentence.split(whereSeparator: \.isWhitespace).map {
            Word(shown: String($0), word: $0.trimmingCharacters(in: .punctuationCharacters))
        }
    }

    /// Seleccionó una parte y se explica el bloque entero: hay que decirlo.
    static func blockNote(unit: String, selection: String) -> String? {
        func normal(_ text: String) -> String {
            text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
        let (whole, part) = (normal(unit), normal(selection))
        guard whole != part, whole.contains(part) else { return nil }
        return "«\(selection)» es parte de este bloque."
    }
}
