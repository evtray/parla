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

    // MARK: - Desde líneas leídas en la pantalla

    /// La oración de la selección entre unas líneas leídas con Vision, para las
    /// apps que no dan contexto (un terminal). Si la selección sale varias
    /// veces, gana la más cercana a `pointer`, en el mismo espacio normalizado
    /// que las cajas. `nil` si no aparece: mejor sin contexto que con el de otra
    /// parte de la pantalla.
    public static func sentence(containing selection: String, in lines: [ReadLine],
                                near pointer: CGPoint) -> String? {
        guard let pattern = pattern(for: selection) else { return nil }
        let lines = lines.sorted { $0.box.maxY > $1.box.maxY }

        // Cada aparición: la primera línea y cuántas ocupa (una, o dos si la
        // selección cae partida entre una línea y la siguiente).
        var found: [(first: Int, count: Int, center: CGPoint)] = []
        for index in lines.indices {
            if lines[index].text.range(of: pattern, options: [.regularExpression,
                                                               .caseInsensitive]) != nil {
                found.append((index, 1, center(lines[index].box)))
            } else if index + 1 < lines.count, adjacent(lines[index], lines[index + 1]),
                      (lines[index].text + " " + lines[index + 1].text)
                        .range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil {
                let both = lines[index].box.union(lines[index + 1].box)
                found.append((index, 2, center(both)))
            }
        }
        guard let best = found.min(by: {
            distance($0.center, pointer) < distance($1.center, pointer)
        }) else { return nil }

        // El bloque: las líneas vecinas sin un hueco de párrafo en medio.
        var first = best.first
        var last = best.first + best.count - 1
        while first > 0, adjacent(lines[first - 1], lines[first]) { first -= 1 }
        while last + 1 < lines.count, adjacent(lines[last], lines[last + 1]) { last += 1 }

        let before = lines[first..<best.first].map(\.text).joined(separator: " ")
        let text = lines[first...last].map(\.text).joined(separator: " ")
        // Se busca desde la línea de la aparición elegida, no desde el
        // principio del bloque, que puede tener otra antes.
        let offset = before.isEmpty ? 0 : before.count + 1
        let from = text.index(text.startIndex, offsetBy: offset)
        guard let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive],
                                     range: from..<text.endIndex)
        else { return nil }
        return sentence(in: text, around: range)
    }

    /// Las palabras de la selección, separadas por cualquier espacio.
    private static func pattern(for selection: String) -> String? {
        let words = selection.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return nil }
        return words.map { NSRegularExpression.escapedPattern(for: String($0)) }
            .joined(separator: "\\s+")
    }

    /// Dos líneas seguidas del mismo bloque: poco hueco entre ellas y el mismo
    /// margen izquierdo. Un hueco de 1,5 alturas de línea ya es otro párrafo.
    private static func adjacent(_ upper: ReadLine, _ lower: ReadLine) -> Bool {
        let gap = upper.box.minY - lower.box.maxY
        let height = max(upper.box.height, lower.box.height)
        return gap < 1.5 * height && abs(upper.box.minX - lower.box.minX) <= 0.03
    }

    private static func center(_ box: CGRect) -> CGPoint {
        CGPoint(x: box.midX, y: box.midY)
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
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
