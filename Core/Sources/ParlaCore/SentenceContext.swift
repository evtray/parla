import Foundation
import NaturalLanguage

/// La oración que rodea lo que el usuario seleccionó: es lo que deja a Claude
/// elegir la acepción de una palabra con varios significados.
public enum SentenceContext {
    /// Un terminal no pone puntos: sin tope, «la oración» sería la pantalla
    /// entera, que es caro de mandar y dice menos que unas líneas.
    public static let maxLength = 300

    /// La oración entera donde está `range`, sin tope de letras ni espacios
    /// alrededor. Un rango vacío es un punto del texto: vale la letra que tiene al lado.
    public static func sentenceRange(in text: String, around range: Range<String.Index>) -> Range<String.Index> {
        guard !text.isEmpty else { return range }
        var range = range
        if range.isEmpty {
            let letter = range.lowerBound == text.endIndex ? text.index(before: text.endIndex) : range.lowerBound
            range = letter..<text.index(after: letter)
        }
        var sentence = wholeSentence(in: text, around: range)
        while !sentence.isEmpty, text[sentence.lowerBound].isWhitespace {
            sentence = text.index(after: sentence.lowerBound)..<sentence.upperBound
        }
        while !sentence.isEmpty, text[text.index(before: sentence.upperBound)].isWhitespace {
            sentence = sentence.lowerBound..<text.index(before: sentence.upperBound)
        }
        return sentence
    }

    /// `nil` si alrededor de la selección no hay nada más que ella.
    public static func sentence(in text: String, around range: Range<String.Index>) -> String? {
        var sentence = wholeSentence(in: text, around: range)
        if text.distance(from: sentence.lowerBound, to: sentence.upperBound) > maxLength {
            sentence = window(in: text, within: sentence, around: range)
        }
        let result = text[sentence].trimmingCharacters(in: .whitespacesAndNewlines)
        let selection = text[range].trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty || result == selection ? nil : result
    }

    private static func wholeSentence(in text: String, around range: Range<String.Index>) -> Range<String.Index> {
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
        return start..<end
    }

    // MARK: - Desde un párrafo que da la app

    /// `offset`: cuántas letras hay en el párrafo antes de la selección. Sin
    /// él, una selección repetida no se adivina: `nil`.
    public static func sentence(in paragraph: String, selection: String, offset: Int?) -> String? {
        var found: [Range<String.Index>] = []
        var from = paragraph.startIndex
        while !selection.isEmpty, let range = paragraph.range(of: selection, range: from..<paragraph.endIndex) {
            found.append(range)
            from = range.upperBound
        }
        if let offset {
            return found
                .min { abs(position($0, in: paragraph) - offset) < abs(position($1, in: paragraph) - offset) }
                .flatMap { sentence(in: paragraph, around: $0) }
        }
        return found.count == 1 ? sentence(in: paragraph, around: found[0]) : nil
    }

    private static func position(_ range: Range<String.Index>, in text: String) -> Int {
        text.distance(from: text.startIndex, to: range.lowerBound)
    }

    // MARK: - Desde líneas leídas en la pantalla

    /// La oración de la selección entre unas líneas leídas con Vision, para las
    /// apps que no dan contexto (un terminal). `pointer` va en el mismo espacio
    /// normalizado que las cajas: si la selección sale varias veces, gana la de
    /// la línea donde está. `nil` si no aparece cerca: mejor sin contexto que
    /// con el de otra parte de la pantalla.
    public static func sentence(containing selection: String, in lines: [ReadLine],
                                near pointer: CGPoint) -> String? {
        guard let pattern = pattern(for: selection) else { return nil }
        let occurrences = lines.indices.flatMap { occurrences(of: pattern, startingAt: $0, in: lines) }
        let near = occurrences.compactMap { occurrence in
            occurrence.closeness(to: pointer).map { (occurrence, $0) }
        }
        guard let best = near.min(by: { $0.1 < $1.1 })?.0 else { return nil }

        // El bloque: las líneas vecinas sin un hueco de párrafo en medio.
        var before: [Int] = []
        while let previous = neighbor(of: before.first ?? best.first, in: lines, above: true) {
            before.insert(previous, at: 0)
        }
        var rest = best.second.map { [best.first, $0] } ?? [best.first]
        while let next = neighbor(of: rest[rest.count - 1], in: lines, above: false) { rest.append(next) }

        let lead = before.map { lines[$0].text + " " }.joined()
        let text = lead + rest.map { lines[$0].text }.joined(separator: " ")
        let start = text.index(text.startIndex, offsetBy: lead.count + best.offset)
        return sentence(in: text, around: start..<text.index(start, offsetBy: best.length))
    }

    /// Una aparición de la selección: en una línea, o partida entre una y la
    /// siguiente.
    private struct Occurrence {
        let first: Int
        let second: Int?
        /// En letras, desde el principio de la primera línea.
        let offset: Int
        let length: Int
        /// Dónde está, más o menos: a lo ancho se estima por el número de letras.
        let boxes: [CGRect]

        /// Primero cuenta la altura, en medias líneas, y después lo que falta a
        /// los lados. `nil` a más de dos líneas: el puntero no está ahí, y lo
        /// que se seleccionó con el teclado puede ser otra aparición.
        func closeness(to pointer: CGPoint) -> (CGFloat, CGFloat)? {
            boxes.compactMap { box -> (CGFloat, CGFloat)? in
                let away = max(box.minY - pointer.y, pointer.y - box.maxY, 0) / max(box.height, .ulpOfOne)
                guard away <= 2 else { return nil }
                return ((away * 2).rounded(.down), max(box.minX - pointer.x, pointer.x - box.maxX, 0))
            }
            .min { $0 < $1 }
        }
    }

    private static func occurrences(of pattern: NSRegularExpression, startingAt index: Int,
                                    in lines: [ReadLine]) -> [Occurrence] {
        let line = lines[index]
        let inLine = matches(of: pattern, in: line.text).map { match in
            Occurrence(first: index, second: nil, offset: match.offset, length: match.length,
                       boxes: [part(of: line, from: match.offset, length: match.length)])
        }
        guard let next = neighbor(of: index, in: lines, above: false) else { return inLine }
        let end = line.text.count
        let split = matches(of: pattern, in: line.text + " " + lines[next].text)
            .filter { $0.offset < end && $0.offset + $0.length > end + 1 }
            .map { match in
                Occurrence(first: index, second: next, offset: match.offset, length: match.length,
                           boxes: [part(of: line, from: match.offset, length: end - match.offset),
                                   part(of: lines[next], from: 0,
                                        length: match.offset + match.length - end - 1)])
            }
        return inLine + split
    }

    private static func matches(of pattern: NSRegularExpression,
                                in text: String) -> [(offset: Int, length: Int)] {
        pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            Range(match.range, in: text).map {
                (position($0, in: text), text.distance(from: $0.lowerBound, to: $0.upperBound))
            }
        }
    }

    private static func part(of line: ReadLine, from offset: Int, length: Int) -> CGRect {
        let letter = line.box.width / CGFloat(max(line.text.count, 1))
        return CGRect(x: line.box.minX + letter * CGFloat(offset), y: line.box.minY,
                      width: letter * CGFloat(length), height: line.box.height)
    }

    /// Las palabras de la selección, enteras y separadas por cualquier espacio:
    /// «it» no está en «with».
    private static func pattern(for selection: String) -> NSRegularExpression? {
        let words = selection.split(whereSeparator: \.isWhitespace)
        guard let first = words.first?.first, let last = words.last?.last else { return nil }
        func isWord(_ character: Character) -> Bool { character.isLetter || character.isNumber }
        let body = words.map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: "\\s+")
        return try? NSRegularExpression(
            pattern: (isWord(first) ? "(?<![\\p{L}\\p{N}])" : "") + body
                + (isWord(last) ? "(?![\\p{L}\\p{N}])" : ""),
            options: .caseInsensitive)
    }

    /// La línea de encima o de debajo, si es del mismo bloque: poco hueco y el
    /// mismo margen izquierdo. Un hueco de 1,5 alturas ya es otro párrafo. Solo
    /// cuentan las que comparten columna: una barra lateral a la misma altura no
    /// está en medio.
    private static func neighbor(of index: Int, in lines: [ReadLine], above: Bool) -> Int? {
        let box = lines[index].box
        let nearest = lines.indices
            .filter { other in
                let candidate = lines[other].box
                return other != index && candidate.minX < box.maxX && candidate.maxX > box.minX
                    && (above ? candidate.midY > box.midY : candidate.midY < box.midY)
            }
            .min { abs(lines[$0].box.midY - box.midY) < abs(lines[$1].box.midY - box.midY) }
        guard let nearest else { return nil }
        let other = lines[nearest].box
        let gap = above ? other.minY - box.maxY : box.minY - other.maxY
        return gap < 1.5 * max(box.height, other.height) && abs(other.minX - box.minX) <= 0.03 ? nearest : nil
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
