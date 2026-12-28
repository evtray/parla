import Foundation

/// Buscar una palabra o un bloque sin encontrarlo dentro de otra: «in» no está
/// en «working».
public enum WholeWord {
    /// La primera aparición, sin distinguir mayúsculas ni acentos.
    public static func range(of phrase: String, in text: String) -> Range<String.Index>? {
        guard !phrase.isEmpty else { return nil }
        var from = text.startIndex
        while let found = text.range(of: phrase, options: [.caseInsensitive, .diacriticInsensitive],
                                     range: from..<text.endIndex) {
            if isWhole(found, in: text) { return found }
            from = text.index(after: found.lowerBound)
        }
        return nil
    }

    /// Ni empieza ni acaba a mitad de palabra. Un borde que ya es un signo vale.
    private static func isWhole(_ range: Range<String.Index>, in text: String) -> Bool {
        let startsInside = range.lowerBound > text.startIndex
            && isLetterOrNumber(text[range.lowerBound])
            && isLetterOrNumber(text[text.index(before: range.lowerBound)])
        let endsInside = range.upperBound < text.endIndex
            && isLetterOrNumber(text[text.index(before: range.upperBound)])
            && isLetterOrNumber(text[range.upperBound])
        return !startsInside && !endsInside
    }

    private static func isLetterOrNumber(_ character: Character) -> Bool {
        character.isLetter || character.isNumber
    }
}
