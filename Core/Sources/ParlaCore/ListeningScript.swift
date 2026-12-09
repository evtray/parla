import Foundation
import NaturalLanguage

/// El texto de la ventana de escucha partido en oraciones, y adónde llevan ⏮
/// y ⏭. Todo en coordenadas UTF-16 (`NSRange`), las mismas de `NSTextView`.
public struct ListeningScript: Sendable, Equatable {
    /// Con más de esto sonando, ⏮ repite la oración; con menos, va a la anterior.
    public static let restartThreshold: TimeInterval = 1.5

    public let text: String
    /// Rangos UTF-16 de cada oración, en orden. Incluyen el espacio que las
    /// sigue, como los da NLTokenizer; las que son solo espacio no cuentan.
    public let sentences: [NSRange]

    public var length: Int { (text as NSString).length }

    public init(text: String) {
        self.text = text
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        sentences = tokenizer.tokens(for: text.startIndex..<text.endIndex)
            .filter { !text[$0].allSatisfy(\.isWhitespace) }
            .map { NSRange($0, in: text) }
    }

    /// La última oración que empieza en la posición o antes. Un clic en el
    /// espacio entre dos oraciones es de la anterior, porque ese espacio es suyo.
    public func sentenceIndex(containing location: Int) -> Int? {
        guard !sentences.isEmpty else { return nil }
        return sentences.lastIndex { $0.location <= location } ?? 0
    }

    /// ⏮ como en un reproductor de música: con la oración ya sonando un rato,
    /// vuelve a su principio; recién empezada, va a la anterior. Sin saber
    /// cuánto lleva (`nil`), cuenta como pasado el umbral.
    public func previousStart(currentSentence: Int, elapsed: TimeInterval?) -> Int {
        guard sentences.indices.contains(currentSentence) else { return 0 }
        if let elapsed, elapsed < Self.restartThreshold, currentSentence > 0 {
            return sentences[currentSentence - 1].location
        }
        return sentences[currentSentence].location
    }

    /// ⏮ con selección: el principio de la oración donde empieza.
    public func previousStart(selection: NSRange) -> Int {
        sentenceIndex(containing: selection.location).map { sentences[$0].location } ?? 0
    }

    /// ⏭: la oración siguiente, o `nil` en la última.
    public func nextStart(currentSentence: Int) -> Int? {
        let next = currentSentence + 1
        return sentences.indices.contains(next) ? sentences[next].location : nil
    }

    /// ⏭ con selección: la oración siguiente a la que contiene su final.
    public func nextStart(selection: NSRange) -> Int? {
        let end = max(selection.location, NSMaxRange(selection) - 1)
        return sentenceIndex(containing: end).flatMap { nextStart(currentSentence: $0) }
    }
}
