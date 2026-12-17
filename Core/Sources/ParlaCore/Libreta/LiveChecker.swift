import Foundation
import NaturalLanguage

public enum IssueKind: Sendable {
    case unknownWord, gluedDigit, repeatedWord
}

/// Un aviso. `range` va en UTF-16 sobre el valor completo del campo, que es lo
/// que entiende Accesibilidad.
public struct Issue: Equatable, Sendable {
    public let range: NSRange
    public let word: String
    public let suggestion: String?
    public let kind: IssueKind
}

/// Informal que no es error (spec §6.3). *Decisión de Claude*; Edwin la amplía
/// en Ajustes.
public enum InformalSeed {
    public static let words = [
        "jaja", "jajaja", "jeje", "xq", "q", "va", "ok", "pues", "chilero", "chilera", "cabal",
        "chance", "patojo", "patoja", "shute", "chucho", "pisto", "aguas", "simón", "sho", "vos", "ahorita", "nel",
    ]
}

/// Busca deslices y faltas claras en un texto en español. No sabe de apps ni de
/// pantallas: recibe el texto y lo que debe saltarse.
public struct LiveChecker: Sendable {
    private let lexicon: any Lexicon
    private let accepted: Set<String>

    /// Palabras que se repiten a propósito («no no», «ya ya»).
    private static let emphatic: Set<String> = [
        "no", "sí", "si", "ya", "ja", "je", "va", "bueno", "claro", "muy", "ay", "uy", "eh", "ah", "oh", "dale",
    ]

    /// Ordinales y unidades que van pegados a un número.
    private static let numberSuffixes: Set<String> = [
        "do", "da", "ro", "ra", "er", "era", "ero", "to", "ta", "vo", "va", "mo", "ma", "no", "na",
        "am", "pm", "hrs", "hr", "min", "seg", "k", "kg", "km", "gb", "mb", "x", "ml", "lt", "cm", "mm",
    ]

    /// Pronombres que el imperativo lleva pegados («mandame», «pasámelo»).
    private static let clitics = ["nos", "los", "las", "les", "me", "te", "se", "lo", "la", "le"]

    public init(lexicon: any Lexicon, accepted: Set<String>) {
        self.lexicon = lexicon
        self.accepted = Set(accepted.map { $0.lowercased() })
    }

    public func check(_ text: String, skipping: [NSRange]) -> [Issue] {
        let skip = skipping + Self.linksAndEmails(in: text)
        var issues: [Issue] = []
        let sentences = NLTokenizer(unit: .sentence)
        sentences.string = text
        sentences.enumerateTokens(in: text.startIndex..<text.endIndex) { sentence, _ in
            issues += checkSentence(text, sentence, skip: skip)
            return true
        }
        return issues
    }

    private func checkSentence(_ text: String, _ sentence: Range<String.Index>, skip: [NSRange]) -> [Issue] {
        let words = NLTokenizer(unit: .word)
        words.string = text
        let tokens = words.tokens(for: sentence)
        if tokens.count >= 3, Self.isEnglish(String(text[sentence])) { return [] }

        var issues: [Issue] = []
        var previous: Range<String.Index>?
        for (index, token) in tokens.enumerated() {
            defer { previous = token }
            let range = NSRange(token, in: text)
            guard !skip.contains(where: { NSIntersectionRange($0, range).length > 0 }) else { continue }
            let word = String(text[token])
            guard word.contains(where: \.isLetter) else { continue }

            if let previous, isRepeat(text, previous, token) {
                // El anterior ya se revisó; se marca el par.
                if issues.last?.range == NSRange(previous, in: text) { issues.removeLast() }
                let pair = NSRange(previous.lowerBound..<token.upperBound, in: text)
                guard !skip.contains(where: { NSIntersectionRange($0, pair).length > 0 }) else { continue }
                issues.append(Issue(range: pair, word: String(text[previous.lowerBound..<token.upperBound]),
                                    suggestion: String(text[previous]), kind: .repeatedWord))
                continue
            }
            if let issue = checkWord(word, range: range, sentenceStart: index == 0) {
                issues.append(issue)
            }
        }
        return issues
    }

    private func checkWord(_ word: String, range: NSRange, sentenceStart: Bool) -> Issue? {
        if word.contains(where: \.isNumber) {
            // Solo un dígito colado en una palabra («que3»): «2do», «Q50» o «10am» son
            // números con su unidad, y corregirlos borraría el número.
            let letters = word.filter { !$0.isNumber }
            guard letters.count >= 3, !Self.numberSuffixes.contains(letters.lowercased()),
                  lexicon.isKnown(letters, language: "es") else { return nil }
            return Issue(range: range, word: word, suggestion: letters, kind: .gluedDigit)
        }
        guard word.count > 1, !isAcceptable(word, sentenceStart: sentenceStart) else { return nil }
        var suggestion = Suggestion.best(for: word, guesses: lexicon.guesses(word))
        if let s = suggestion, word.first?.isUppercase == true, s.first?.isLowercase == true {
            suggestion = s.prefix(1).uppercased() + s.dropFirst()
        }
        return Issue(range: range, word: word, suggestion: suggestion, kind: .unknownWord)
    }

    private func isAcceptable(_ word: String, sentenceStart: Bool) -> Bool {
        if accepted.contains(word.lowercased()) { return true }
        // Nombre propio a media frase.
        if !sentenceStart, word.first?.isUppercase == true { return true }
        if lexicon.isKnown(word, language: "es") || lexicon.isKnown(word, language: "en") { return true }
        return isVoseo(word)
    }

    /// Voseo: «sabés», «tenés», «querés», «decís» (presente) y «mandá», «decime»,
    /// «andate», «pasámelo» (imperativo). Vale si su infinitivo existe.
    private func isVoseo(_ word: String) -> Bool {
        let w = word.lowercased()
        let plain: [Character: Character] = ["á": "a", "é": "e", "í": "i"]
        // Presente: «tenés» → «tener»; la misma forma sin tilde también vale («sabes»).
        if w.count > 3, w.hasSuffix("s"), let accented = w.dropLast().last, let vowel = plain[accented] {
            let stem = String(w.dropLast(2))
            let infinitive = stem + (vowel == "a" ? "ar" : vowel == "e" ? "er" : "ir")
            if isKnownInfinitive(infinitive) || lexicon.isKnown(stem + String(vowel) + "s", language: "es") {
                return true
            }
        }
        // Imperativo, con hasta dos pronombres pegados: «pasámelo» → «pasá» → «pasar».
        var rest = w
        for _ in 0..<2 {
            guard let clitic = Self.clitics.first(where: { rest.hasSuffix($0) && rest.count > $0.count + 2 })
            else { break }
            rest.removeLast(clitic.count)
            if isImperative(rest) { return true }
        }
        return rest == w && isImperative(rest)
    }

    /// «mandá», «decí», «vení», «manda» + r = infinitivo conocido.
    private func isImperative(_ stem: String) -> Bool {
        let plain: [Character: Character] = ["á": "a", "é": "e", "í": "i", "a": "a", "e": "e", "i": "i"]
        guard stem.count >= 2, let last = stem.last, let vowel = plain[last] else { return false }
        return isKnownInfinitive(String(stem.dropLast()) + String(vowel) + "r")
    }

    private func isKnownInfinitive(_ word: String) -> Bool {
        word.count >= 4 && lexicon.isKnown(word, language: "es")
    }

    /// Dos palabras iguales seguidas, separadas solo por espacios.
    private func isRepeat(_ text: String, _ a: Range<String.Index>, _ b: Range<String.Index>) -> Bool {
        let first = text[a].lowercased()
        guard first == text[b].lowercased(), !Self.emphatic.contains(first),
              text[a].contains(where: \.isLetter) else { return false }
        return text[a.upperBound..<b.lowerBound].allSatisfy { $0 == " " || $0 == "\u{00A0}" }
    }

    /// Frase de tres palabras o más que el sistema da por inglés con 0,7 o más.
    private static func isEnglish(_ sentence: String) -> Bool {
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.spanish, .english]
        recognizer.processString(sentence)
        return (recognizer.languageHypotheses(withMaximum: 2)[.english] ?? 0) >= 0.7
    }

    private static func linksAndEmails(in text: String) -> [NSRange] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        else { return [] }
        return detector.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
            .map(\.range)
    }
}

extension LiveChecker {
    /// La frase que contiene `range`, recortada: lo que se guarda con cada corrección.
    public static func sentence(containing range: NSRange, in text: String) -> String {
        guard let target = Range(range, in: text) else { return "" }
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        let sentence = tokenizer.tokenRange(for: target)
        return text[sentence].trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
