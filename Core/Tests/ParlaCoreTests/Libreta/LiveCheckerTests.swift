import Foundation
import Testing
@testable import ParlaCore

/// Léxico de prueba: listas fijas por idioma y sugerencias fijas.
struct FakeLexicon: Lexicon {
    var spanish: Set<String> = ["hola", "ver", "lo", "que", "qué", "pasa", "quiero", "quieres", "sabes",
                                "voy", "con", "al", "mira", "es", "nuevo", "no", "bien", "está", "ir", "él",
                                "el", "piso", "te", "paso", "a", "las", "son", "la", "vez", "era"]
    var english: Set<String> = ["deploy", "see", "you", "tomorrow", "at", "the", "office"]
    var suggestions: [String: [String]] = ["quiereo": ["quieres", "quiero"], "Quiereo": ["Quieres", "Quiero"]]

    func isKnown(_ word: String, language: String) -> Bool {
        (language == "es" ? spanish : english).contains(word.lowercased())
    }
    func guesses(_ word: String) -> [String] { suggestions[word] ?? [] }
}

private let checker = LiveChecker(lexicon: FakeLexicon(), accepted: Set(InformalSeed.words))

@Test func deslices() {
    let issues = checker.check("hola quiereo ver, lo que3 que que pasa", skipping: [])
    #expect(issues.map(\.word) == ["quiereo", "que3", "que que"])
    #expect(issues.map(\.suggestion) == ["quiero", "que", "que"])
    #expect(issues.map(\.kind) == [.unknownWord, .gluedDigit, .repeatedWord])
}

@Test func rangosEnUTF16ConEmojiYTildeDescompuesta() {
    let text = "😀 e\u{301}l quiereo"
    #expect(checker.check(text, skipping: []).first?.range == (text as NSString).range(of: "quiereo"))
}

@Test func noDaLaLata() {
    #expect(checker.check("jaja xq chilero, vos sabés que voy con Diegorat al deploy", skipping: []).isEmpty)
}

@Test func repetirParaEnfatizarNoEsError() {
    #expect(checker.check("no no, está bien", skipping: []).isEmpty)
    #expect(checker.check("no no está bien", skipping: []).isEmpty)
}

@Test func frasesEnInglesNoSeRevisan() {
    #expect(checker.check("see you tomorrow at the office", skipping: []).isEmpty)
}

@Test func urlsCorreosYNumeros() {
    #expect(checker.check("mira https://x.com/quiereo y e@x.com 1234", skipping: []).isEmpty)
}

@Test func loSaltadoNoSeRevisa() {
    let text = "hola quiereo"
    #expect(checker.check(text, skipping: [(text as NSString).range(of: "quiereo")]).isEmpty)
    #expect(checker.check("hola que que", skipping: [NSRange(location: 9, length: 3)]).isEmpty)
}

@Test func diccionarioPersonal() {
    let text = "Lumitex es nuevo"
    #expect(checker.check(text, skipping: []).map(\.word) == ["Lumitex"])
    let personal = LiveChecker(lexicon: FakeLexicon(), accepted: ["lumitex"])
    #expect(personal.check(text, skipping: []).isEmpty)
}

@Test func alPrincipioDeFraseLaSugerenciaVaEnMayuscula() {
    #expect(checker.check("Quiereo ir", skipping: []).first?.suggestion == "Quiero")
}

@Test func sinSugerenciaElAvisoSigue() {
    let issues = checker.check("hola zzxq", skipping: [])
    #expect(issues.map(\.word) == ["zzxq"])
    #expect(issues.first?.suggestion == nil)
}

@Test func numerosConLetrasQueNoSonDeslices() {
    for text in ["el 2do piso", "te paso Q50", "a las 10am", "son 5km", "la 3era vez"] {
        #expect(checker.check(text, skipping: []).isEmpty, "\(text)")
    }
}
