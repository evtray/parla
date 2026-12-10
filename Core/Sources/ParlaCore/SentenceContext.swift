import Foundation
import NaturalLanguage

/// La oración que rodea lo que el usuario seleccionó: es lo que deja a Claude
/// elegir la acepción de una palabra con varios significados.
public enum SentenceContext {
    /// Un terminal no pone puntos: sin tope, «la oración» sería la pantalla
    /// entera, que es caro de mandar y dice menos que unas líneas.
    public static let maxLength = 300

    /// `nil` si alrededor de la selección no hay nada más que ella.
    public static func sentence(in text: String, around range: Range<String.Index>) -> String? {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.setLanguage(.english)
        tokenizer.string = text
        var start = range.lowerBound
        var end = range.upperBound
        // Una selección que cruza el final de una oración se lleva las dos.
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { token, _ in
            if token.overlaps(range) {
                start = min(start, token.lowerBound)
                end = max(end, token.upperBound)
            }
            return token.lowerBound < range.upperBound
        }
        var sentence = start..<end
        if text.distance(from: start, to: end) > maxLength {
            sentence = window(in: text, within: sentence, around: range)
        }
        let result = text[sentence].trimmingCharacters(in: .whitespacesAndNewlines)
        let selection = text[range].trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty || result == selection ? nil : result
    }

    /// `maxLength` letras centradas en la selección, sin cortar palabras.
    private static func window(in text: String, within bounds: Range<String.Index>,
                               around range: Range<String.Index>) -> Range<String.Index> {
        let selected = text.distance(from: range.lowerBound, to: range.upperBound)
        guard selected < maxLength else { return range }
        let before = text.distance(from: bounds.lowerBound, to: range.lowerBound)
        let after = text.distance(from: range.upperBound, to: bounds.upperBound)
        let spare = maxLength - selected
        var left = min(before, spare / 2)
        let right = min(after, spare - left)
        left = min(before, spare - right)

        var start = text.index(range.lowerBound, offsetBy: -left)
        var end = text.index(range.upperBound, offsetBy: right)
        // A media palabra por la izquierda: se salta hasta el siguiente espacio.
        if start > bounds.lowerBound, !text[text.index(before: start)].isWhitespace {
            while start < range.lowerBound, !text[start].isWhitespace {
                start = text.index(after: start)
            }
        }
        // Y por la derecha, se retrocede hasta el espacio anterior.
        if end < bounds.upperBound, !text[end].isWhitespace {
            while end > range.upperBound, !text[text.index(before: end)].isWhitespace {
                end = text.index(before: end)
            }
        }
        return start..<end
    }
}
