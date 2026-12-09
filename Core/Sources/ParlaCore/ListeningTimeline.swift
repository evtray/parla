import Foundation

/// Las palabras de lo que se sintetizó, con dónde empieza cada una en el
/// audio. Con la posición del reproductor dice qué palabra suena.
///
/// Los desplazamientos van en **bytes** del formato de los buffers, como
/// `AVSpeechSynthesisMarker.byteSampleOffset`: con las voces de Apple, Float32
/// mono, 4 bytes por frame.
public struct ListeningTimeline: Sendable, Equatable {
    public struct Word: Sendable, Equatable {
        /// En el texto completo, no en la subcadena sintetizada.
        public let range: NSRange
        public let byteOffset: Int

        public init(range: NSRange, byteOffset: Int) {
            self.range = range
            self.byteOffset = byteOffset
        }
    }

    /// Dónde empieza, en el texto completo, la subcadena que se sintetizó.
    public let start: Int
    /// Ordenadas por `byteOffset`.
    public private(set) var words: [Word] = []

    public init(start: Int) {
        self.start = start
    }

    /// `range` es relativo a la subcadena, como `AVSpeechSynthesisMarker.textRange`.
    public mutating func addWord(range: NSRange, byteOffset: Int) {
        let word = Word(range: NSRange(location: start + range.location, length: range.length),
                        byteOffset: byteOffset)
        words.insert(word, at: firstIndex { $0.byteOffset > byteOffset })
    }

    /// La última palabra que empezó en el desplazamiento o antes; `nil` antes
    /// de la primera.
    public func word(atByteOffset offset: Int) -> NSRange? {
        let after = firstIndex { $0.byteOffset > offset }
        return after > 0 ? words[after - 1].range : nil
    }

    /// Dónde empieza en el audio la primera palabra que está en la posición o
    /// después: para saber cuánto lleva sonando una oración.
    public func byteOffset(ofFirstWordFrom location: Int) -> Int? {
        words.filter { $0.range.location >= location }.map(\.byteOffset).min()
    }

    /// Búsqueda binaria: el primer índice que cumple `isAfter`, que tiene que
    /// ser falso y luego verdadero a lo largo de `words`.
    private func firstIndex(where isAfter: (Word) -> Bool) -> Int {
        var low = 0
        var high = words.count
        while low < high {
            let middle = (low + high) / 2
            if isAfter(words[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}
