import Foundation

public enum WordRange {

    /// Primera aparición de la palabra completa. En UTF-16, que es como cuenta
    /// Accesibilidad: un emoji ocupa dos.
    public static func utf16(of word: String, in text: String) -> NSRange? {
        let letter = "[\\p{L}\\p{M}\\p{N}_]"
        let pattern = "(?<!\(letter))" + NSRegularExpression.escapedPattern(for: word) + "(?!\(letter))"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let all = NSRange(location: 0, length: (text as NSString).length)
        return regex.firstMatch(in: text, range: all)?.range
    }
}
