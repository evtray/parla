import Foundation

/// Un texto con los datos sensibles tapados. Cada dato es `⟦n⟧`, con `n` desde
/// 1 en el orden en que aparece.
public struct Redacted: Sendable, Equatable {
    /// Dónde está cada marcador en el texto tapado y qué ocupaba en el original.
    public struct Marker: Sendable, Equatable {
        public let redacted: NSRange
        public let original: NSRange
    }

    public let text: String
    public let originals: [String]
    public let markers: [Marker]

    init(text: String, originals: [String], markers: [Marker] = []) {
        self.text = text
        self.originals = originals
        self.markers = markers
    }

    /// Lleva un rango del texto tapado al original. `nil` si parte un marcador.
    public func originalRange(for range: NSRange) -> NSRange? {
        guard let start = originalOffset(range.location),
              let end = originalOffset(NSMaxRange(range)) else { return nil }
        return NSRange(location: start, length: end - start)
    }

    private func originalOffset(_ offset: Int) -> Int? {
        var delta = 0
        for marker in markers {
            if offset <= marker.redacted.location { break }
            guard offset >= NSMaxRange(marker.redacted) else { return nil }
            delta += marker.original.length - marker.redacted.length
        }
        return offset + delta
    }

    /// Devuelve los datos a su sitio en un trozo que vino de Claude. Un marcador
    /// sin original se deja como está.
    public func restore(_ s: String) -> String {
        guard !originals.isEmpty, let regex = try? NSRegularExpression(pattern: "⟦(\\d+)⟧") else { return s }
        var out = s
        let ns = s as NSString
        for match in regex.matches(in: s, range: NSRange(location: 0, length: ns.length)).reversed() {
            guard let n = Int(ns.substring(with: match.range(at: 1))), originals.indices.contains(n - 1),
                  let range = Range(match.range, in: out) else { continue }
            out.replaceSubrange(range, with: originals[n - 1])
        }
        return out
    }
}

/// Tapa en el Mac lo que no debe salir de él (spec original §5.1): correos,
/// URLs, teléfonos, números largos (tarjetas, DPI, cuentas) y cadenas con forma
/// de clave. Reduce el riesgo; no lo garantiza.
public enum Redactor {
    /// 8 o más dígitos, con espacios o guiones sueltos entre ellos.
    private static let longNumber = try! NSRegularExpression(pattern: "\\d(?:[ -]?\\d){7,}")
    /// 20 o más caracteres seguidos sin espacios; cuenta solo si mezcla letras y dígitos.
    private static let keyLike = try! NSRegularExpression(pattern: "(?<![\\w-])[A-Za-z0-9_-]{20,}(?![\\w-])")

    public static func redact(_ text: String) -> Redacted {
        let ns = text as NSString
        let all = NSRange(location: 0, length: ns.length)
        var ranges: [NSRange] = []

        let types: NSTextCheckingResult.CheckingType = [.link, .phoneNumber]
        if let detector = try? NSDataDetector(types: types.rawValue) {
            ranges += detector.matches(in: text, range: all).map(\.range)
        }
        ranges += longNumber.matches(in: text, range: all).map(\.range)
        ranges += keyLike.matches(in: text, range: all).map(\.range).filter { range in
            let s = ns.substring(with: range)
            return s.contains(where: \.isLetter) && s.contains(where: \.isNumber)
        }

        let merged = merge(ranges)
        guard !merged.isEmpty else { return Redacted(text: text, originals: []) }
        let originals = merged.map { ns.substring(with: $0) }
        let out = NSMutableString(string: text)
        for (index, range) in merged.enumerated().reversed() {
            out.replaceCharacters(in: range, with: "⟦\(index + 1)⟧")
        }
        var markers: [Redacted.Marker] = []
        var delta = 0
        for (index, range) in merged.enumerated() {
            let length = ("⟦\(index + 1)⟧" as NSString).length
            markers.append(.init(redacted: NSRange(location: range.location + delta, length: length), original: range))
            delta += length - range.length
        }
        return Redacted(text: out as String, originals: originals, markers: markers)
    }

    /// Une los rangos que se solapan o se tocan, en orden.
    private static func merge(_ ranges: [NSRange]) -> [NSRange] {
        var result: [NSRange] = []
        for range in ranges.sorted(by: { $0.location < $1.location }) where range.length > 0 {
            if let last = result.last, range.location <= NSMaxRange(last) {
                result[result.count - 1] = NSUnionRange(last, range)
            } else {
                result.append(range)
            }
        }
        return result
    }
}
