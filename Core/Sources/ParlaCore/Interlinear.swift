import Foundation
import NaturalLanguage

/// Un trozo del original con su traducción debajo: una oración, un bloque
/// entero o una celda.
public struct InterlinearPair: Sendable, Equatable {
    public let source: String
    public let result: String

    public init(source: String, result: String) {
        self.source = source
        self.result = result
    }
}

/// Un bloque de la tarjeta en la vista intercalada. Lleva la forma del
/// original: su nivel, su número y su sangría.
public enum InterlinearBlock: Sendable, Equatable {
    case paragraph([InterlinearPair])
    case heading(level: Int, [InterlinearPair])
    case listItem(ordered: Bool, number: Int?, depth: Int, [InterlinearPair])
    /// Cada celda con su traducción; sin partir en oraciones.
    case table(header: [InterlinearPair], rows: [[InterlinearPair]])
}

/// Empareja el original de una captura con su resultado, oración a oración.
///
/// Nunca empareja a ciegas: si dos bloques no tienen las mismas oraciones,
/// ese bloque va entero bajo entero; si los textos no tienen la misma forma,
/// no hay vista intercalada.
public enum Interlinear {
    /// `nil` si las dos estructuras no casan bloque a bloque.
    public static func pair(source: String, result: String) -> [InterlinearBlock]? {
        let sourceBlocks = CardMarkdown.parse(source)
        let resultBlocks = CardMarkdown.parse(result)
        guard !sourceBlocks.isEmpty, sourceBlocks.count == resultBlocks.count else { return nil }

        var blocks: [InterlinearBlock] = []
        for (original, translated) in zip(sourceBlocks, resultBlocks) {
            guard let block = pair(original, translated) else { return nil }
            blocks.append(block)
        }
        return blocks
    }

    /// Las oraciones de un texto, sin espacios alrededor; vacías fuera.
    public static func sentences(_ text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex)
            .map { text[$0].trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    // MARK: - Privado

    private static func pair(_ original: CardBlock, _ translated: CardBlock) -> InterlinearBlock? {
        switch (original, translated) {
        case (.paragraph(let source), .paragraph(let result)):
            return .paragraph(sentencePairs(source, result))
        case (.heading(let level, let source), .heading(_, let result)):
            return .heading(level: level, sentencePairs(source, result))
        case (.listItem(let ordered, let number, let depth, let source),
              .listItem(let otherOrdered, _, let otherDepth, let result))
            where ordered == otherOrdered && depth == otherDepth:
            return .listItem(ordered: ordered, number: number, depth: depth,
                             sentencePairs(source, result))
        case (.table(let sourceHeader, let sourceRows), .table(let resultHeader, let resultRows)):
            guard sourceHeader.count == resultHeader.count,
                  sourceRows.count == resultRows.count else { return nil }
            return .table(header: cellPairs(sourceHeader, resultHeader),
                          rows: zip(sourceRows, resultRows).map(cellPairs))
        default:
            return nil
        }
    }

    /// Oración con oración si las dos listas casan; si no, el texto entero.
    private static func sentencePairs(_ source: String, _ result: String) -> [InterlinearPair] {
        let originals = sentences(source)
        let translations = sentences(result)
        guard originals.count == translations.count,
              (originals + translations).allSatisfy(hasBalancedInline) else {
            return [InterlinearPair(source: source, result: result)]
        }
        return zip(originals, translations).map(InterlinearPair.init)
    }

    /// Las filas de una tabla ya tienen tantas celdas como su cabecera.
    private static func cellPairs(_ source: [String], _ result: [String]) -> [InterlinearPair] {
        zip(source, result).map(InterlinearPair.init)
    }

    /// Una oración que corta una negrita, una cursiva o un código dejaría los
    /// símbolos sueltos en pantalla. Los `_` no cuentan: salen en identificadores.
    private static func hasBalancedInline(_ sentence: String) -> Bool {
        let bold = sentence.components(separatedBy: "**").count - 1
        let italic = sentence.replacingOccurrences(of: "**", with: "")
            .filter { $0 == "*" }.count
        let code = sentence.filter { $0 == "`" }.count
        return bold.isMultiple(of: 2) && italic.isMultiple(of: 2) && code.isMultiple(of: 2)
    }
}
