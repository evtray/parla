import Testing
@testable import ParlaCore

private func found(_ phrase: String, in text: String) -> Substring? {
    WholeWord.range(of: phrase, in: text).map { text[$0.lowerBound...] }
}

@Test func laFraseSeEncuentraComoPalabraEntera() {
    #expect(found("in", in: "She is working in Lima.") == "in Lima.")
    #expect(found("set", in: "Open the settings.") == nil)
    #expect(found("Get back", in: "We'll get back to you.") == "get back to you.")
}

@Test func sinDistinguirAcentosNiSignosEnLosBordes() {
    #expect(found("responderé", in: "Te respondere pronto.") == "respondere pronto.")
    #expect(found("(beta)", in: "Parla(beta)x") == "(beta)x")
    #expect(found("", in: "nada") == nil)
}

@Test func laTraduccionNoSeResaltaDentroDeOtraPalabra() {
    let card = LookupCard(kind: .word, unit: "in", sentenceTranslation: "Viene entre semana en tren.",
                          inTranslation: "en")
    #expect(card.translationHighlight.map { String(card.sentenceTranslation[$0.lowerBound...]) } == "en tren.")
}
