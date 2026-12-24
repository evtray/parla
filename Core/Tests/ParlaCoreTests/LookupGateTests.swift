import Testing
@testable import ParlaCore

@Test(arguments: ["", "   ", "\n\t "])
func soloEspaciosEsVacio(_ text: String) {
    #expect(LookupGate.check(text) == .empty)
}

@Test func seRecortanLosEspaciosDeAlrededor() {
    #expect(LookupGate.check("  went\n") == .ok("went"))
}

@Test func masDe600LetrasEsDemasiado() {
    #expect(LookupGate.check(String(repeating: "a", count: 600)) == .ok(String(repeating: "a", count: 600)))
    #expect(LookupGate.check(String(repeating: "a", count: 601)) == .tooLong)
}

@Test(arguments: ["Quedamos mañana a las diez", "No puedo abrir el archivo que me mandaste ayer."])
func espanolClaroNoSeManda(_ text: String) {
    #expect(LookupGate.check(text) == .spanish)
}

/// «actual» y «once» existen en los dos idiomas: con una o dos palabras no se
/// puede saber, y equivocarse sería no contestar.
@Test(arguments: ["actual", "once", "a", "sensible", "come back"])
func unaPalabraSueltaSiempreVa(_ text: String) {
    #expect(LookupGate.check(text) == .ok(text))
}

@Test(arguments: ["the deadline es mañana", "We will get back to you soon.", "git push --force"])
func loQueNoEsEspanolClaroVa(_ text: String) {
    #expect(LookupGate.check(text) == .ok(text))
}
