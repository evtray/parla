import Foundation
import Testing
@testable import ParlaCore

private func decode(_ json: String) throws -> LookupCard {
    try JSONDecoder().decode(LookupCard.self, from: Data(json.utf8))
}

private func card(translation: String = "", fragment: String = "", savedSense: Int = -1) -> LookupCard {
    LookupCard(kind: .word, unit: "get back to", lemma: "get back to", meaning: "responderle a alguien",
               sentenceTranslation: translation, inTranslation: fragment, savedSense: savedSense)
}

@Test func decodificaUnaPalabraConSuContexto() throws {
    let card = try decode(#"""
        {"kind":"word","unit":"get back to","lemma":"get back to","meaning":"responderle a alguien",
         "meanings":[],"sentenceTranslation":"Te responderemos pronto.","inTranslation":"Te responderemos",
         "verbs":[],"pattern":{"formula":"","note":""},"parts":[],
         "warning":"No es «regresar» aquí.","level":"A2","savedSense":-1}
        """#)
    #expect(card.kind == .word)
    #expect(card.unit == "get back to")
    #expect(card.meaning == "responderle a alguien")
    #expect(card.level == "A2")
}

@Test func decodificaUnaPalabraSinContextoConSusAcepciones() throws {
    let card = try decode(#"""
        {"kind":"word","unit":"issue","lemma":"issue","meaning":"",
         "meanings":["problema","tema, asunto","número de una revista"],
         "sentenceTranslation":"","inTranslation":"","verbs":[],"pattern":{"formula":"","note":""},
         "parts":[],"warning":"","level":"B1","savedSense":-1}
        """#)
    #expect(card.meaning.isEmpty)
    #expect(card.meanings == ["problema", "tema, asunto", "número de una revista"])
}

@Test func decodificaUnVerboConSusCincoFormas() throws {
    let card = try decode(#"""
        {"kind":"verb","unit":"went","lemma":"go","meaning":"fue","meanings":[],
         "sentenceTranslation":"","inTranslation":"",
         "verbs":[{"base":"go","spanish":"ir","tense":"Pasado simple","spanishTense":"fue / iba",
                   "forms":["go","goes","went","gone","going"],"irregular":true}],
         "pattern":{"formula":"","note":""},"parts":[],"warning":"","level":"A1","savedSense":0}
        """#)
    let verb = try #require(card.verbs.first)
    #expect(verb.base == "go")
    #expect(verb.forms.count == 5)
    #expect(verb.irregular)
}

@Test func decodificaUnPatron() throws {
    let card = try decode(#"""
        {"kind":"pattern","unit":"look forward to seeing","lemma":"look forward to + -ing",
         "meaning":"tener ganas de algo","meanings":[],"sentenceTranslation":"","inTranslation":"",
         "verbs":[],"pattern":{"formula":"look forward to + -ing","note":"«to» es preposición: va -ing."},
         "parts":[],"warning":"","level":"B1","savedSense":-1}
        """#)
    #expect(card.pattern.formula == "look forward to + -ing")
}

@Test func decodificaUnaOracionConPartesYVerbos() throws {
    let verb = #"{"base":"look","spanish":"mirar","tense":"Futuro (will)","spanishTense":"revisaré","forms":[],"irregular":false}"#
    let card = try decode(#"""
        {"kind":"sentence","unit":"I'll look into it.","lemma":"","meaning":"","meanings":[],
         "sentenceTranslation":"Lo reviso.","inTranslation":"","verbs":[\#(verb),\#(verb)],
         "pattern":{"formula":"","note":""},
         "parts":[{"english":"look into","spanish":"revisar"}],"warning":"","level":"A2","savedSense":-1}
        """#)
    #expect(card.verbs.count == 2)
    #expect(card.parts == [LookupPart(english: "look into", spanish: "revisar")])
}

@Test func seResaltaElTrozoDeLaTraduccion() throws {
    let card = card(translation: "Te responderemos pronto.", fragment: "responderemos")
    let range = try #require(card.translationHighlight)
    #expect(card.sentenceTranslation[range] == "responderemos")
}

@Test func sinTildesNiMayusculasTambienSeResalta() throws {
    let card = card(translation: "Él te llamará mañana.", fragment: "el te llamara")
    let range = try #require(card.translationHighlight)
    #expect(card.sentenceTranslation[range] == "Él te llamará")
}

/// Es la señal de que Claude pudo elegir mal la acepción: no se resalta nada.
@Test func siElTrozoNoEstaNoSeResalta() {
    #expect(card(translation: "Te responderemos pronto.", fragment: "regresar").translationHighlight == nil)
    #expect(card(translation: "Te responderemos pronto.", fragment: "  ").translationHighlight == nil)
    #expect(card(translation: "", fragment: "responderemos").translationHighlight == nil)
}

@Test func elSentidoGuardadoSeBuscaPorSuNumero() {
    let first = SavedSense(id: UUID(), lemma: "go", meaning: "ir")
    let second = SavedSense(id: UUID(), lemma: "go", meaning: "funcionar")
    let query = LookupQuery(selection: "went", savedSenses: [first, second])
    #expect(card(savedSense: 1).matchedSense(in: query) == second)
    #expect(card(savedSense: 0).matchedSense(in: query) == first)
}

@Test func unSentidoGuardadoFueraDeRangoEsNinguno() {
    let query = LookupQuery(selection: "went", savedSenses: [
        SavedSense(id: UUID(), lemma: "go", meaning: "ir"),
        SavedSense(id: UUID(), lemma: "go", meaning: "funcionar"),
    ])
    #expect(card(savedSense: 5).matchedSense(in: query) == nil)
    #expect(card(savedSense: -1).matchedSense(in: query) == nil)
}
