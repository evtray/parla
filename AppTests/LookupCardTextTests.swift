import ParlaCore
import Testing
@testable import Parla

private func verb(tense: String = "Pasado simple", spanishTense: String = "fue / iba",
                  forms: [String] = ["go", "goes", "went", "gone", "going"]) -> LookupVerb {
    LookupVerb(base: "go", spanish: "ir", tense: tense, spanishTense: spanishTense,
               forms: forms, irregular: true)
}

@Test func elTiempoLlevaSuEquivalente() {
    #expect(LookupCardText.tense(verb()) == "Pasado simple → «fue / iba»")
}

@Test func sinEquivalenteElTiempoVaSolo() {
    #expect(LookupCardText.tense(verb(spanishTense: "")) == "Pasado simple")
    #expect(LookupCardText.tense(verb(tense: "", spanishTense: "")) == "")
}

@Test func lasFormasVanSeparadasPorPuntos() {
    #expect(LookupCardText.forms(verb()) == "go · goes · went · gone · going")
}

@Test func sinCincoFormasSeEnsenanLasQueHay() {
    #expect(LookupCardText.forms(verb(forms: ["go", "", "went"])) == "go · went")
    #expect(LookupCardText.forms(verb(forms: [])) == "")
}

@Test func elVerboConsultadoLlevaSuInfinitivo() {
    #expect(LookupCardText.verbTitle(verb(), of: "went") == "went → go (ir)")
    #expect(LookupCardText.verbTitle(verb(), of: "go") == "go (ir)")
    #expect(LookupCardText.verbTitle(verb(), of: nil) == "go (ir)")
}

@Test func lasPalabrasPulsablesSinPuntuacion() {
    let words = LookupCardText.words(in: "I'll look into it, tomorrow.")
    #expect(words.map(\.word) == ["I'll", "look", "into", "it", "tomorrow"])
    // A la vista, la oración sigue entera.
    #expect(words.map(\.shown) == ["I'll", "look", "into", "it,", "tomorrow."])
}

@Test func unSignoSueltoSeVePeroNoSePulsa() {
    let words = LookupCardText.words(in: "Yes — really")
    #expect(words.map(\.shown) == ["Yes", "—", "really"])
    #expect(words.map(\.word) == ["Yes", "", "really"])
}

@Test func siSeExplicaElBloqueEnteroLoDice() {
    #expect(LookupCardText.blockNote(unit: "get back to", selection: "get") == "«get» es parte de este bloque.")
    #expect(LookupCardText.blockNote(unit: "Get back to", selection: "get  back to") == nil)
    #expect(LookupCardText.blockNote(unit: "went", selection: "went") == nil)
}
