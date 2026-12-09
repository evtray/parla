import Foundation
import Testing
@testable import ParlaCore

@Test func partirEnOracionesDaRangosUTF16() {
    #expect(ListeningScript(text: "Hello there. How are you?").sentences
            == [NSRange(location: 0, length: 13), NSRange(location: 13, length: 12)])
}
@Test func unaLineaSinPuntoEsSuPropiaOracion() {
    #expect(ListeningScript(text: "Quarterly report\nRevenue grew by 12%. Costs rose.").sentences
            == [NSRange(location: 0, length: 17), NSRange(location: 17, length: 21),
                NSRange(location: 38, length: 11)])
}
@Test func lasLineasEnBlancoNoSonOraciones() {
    #expect(ListeningScript(text: "First paragraph.\n\nSecond one here.").sentences
            == [NSRange(location: 0, length: 17), NSRange(location: 18, length: 16)])
}
@Test func losEmojisCuentanComoDosUnidadesUTF16() {
    #expect(ListeningScript(text: "I love it 😀. Yes.").sentences
            == [NSRange(location: 0, length: 14), NSRange(location: 14, length: 4)])
}
@Test func unTextoSoloDeEspaciosNoTieneOraciones() {
    let script = ListeningScript(text: "  \n ")
    #expect(script.sentences.isEmpty)
    #expect(script.sentenceIndex(containing: 0) == nil)
}
@Test func unClicEnElEspacioEntreOracionesEsDeLaAnterior() {
    let script = ListeningScript(text: "Hello there. How are you?")
    #expect(script.sentenceIndex(containing: 12) == 0)
    #expect(script.sentenceIndex(containing: 13) == 1)
}
@Test func unClicMasAllaDelFinalEsLaUltimaOracion() {
    #expect(ListeningScript(text: "Hello there. How are you?").sentenceIndex(containing: 99) == 1)
}
// "One. " (0,5) · "Two. " (5,5) · "Three." (10,6)
@Test func atrasTrasElUmbralRepiteLaOracionActual() {
    let script = ListeningScript(text: "One. Two. Three.")
    #expect(script.previousStart(currentSentence: 1, elapsed: 2.0) == 5)
    #expect(script.previousStart(currentSentence: 1, elapsed: nil) == 5)
}
@Test func atrasAntesDelUmbralVaALaAnterior() {
    #expect(ListeningScript(text: "One. Two. Three.").previousStart(currentSentence: 1, elapsed: 0.5) == 0)
}
@Test func atrasEnLaPrimeraOracionSeQuedaEnElla() {
    #expect(ListeningScript(text: "One. Two. Three.").previousStart(currentSentence: 0, elapsed: 0.2) == 0)
}
@Test func adelanteVaALaSiguienteYEnLaUltimaNoHaceNada() {
    let script = ListeningScript(text: "One. Two. Three.")
    #expect(script.nextStart(currentSentence: 0) == 5)
    #expect(script.nextStart(currentSentence: 2) == nil)
}
@Test func atrasConSeleccionVaAlPrincipioDeSuOracion() {
    #expect(ListeningScript(text: "One. Two. Three.")
            .previousStart(selection: NSRange(location: 6, length: 2)) == 5)
}
@Test func adelanteConSeleccionVaTrasLaOracionDondeTermina() {
    let script = ListeningScript(text: "One. Two. Three.")
    // Empieza en la oración 0 y termina en la 1 (índice 6): la siguiente es la 2.
    #expect(script.nextStart(selection: NSRange(location: 2, length: 5)) == 10)
    #expect(script.nextStart(selection: NSRange(location: 11, length: 3)) == nil)
}
