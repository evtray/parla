import Testing
@testable import Parla

@Test func elLadoEnInglesSeLeeEnIngles() {
    #expect(ListeningLanguage.language(origin: "voice", kind: nil, text: "Pronto.", hasVoices: { _ in true }) == "en")
    #expect(ListeningLanguage.language(origin: "system", kind: nil, text: "Taxi!", hasVoices: { _ in true }) == "en")
    #expect(ListeningLanguage.language(origin: "screen", kind: "translate", text: "Bravo!", hasVoices: { _ in true }) == "en")
}
@Test func unaCapturaDeEntenderDetectaSuIdioma() {
    #expect(ListeningLanguage.language(origin: "screen", kind: "understand",
                                       text: "Je suis désolée, je ne pourrai pas venir ce soir.",
                                       hasVoices: { _ in true }) == "fr")
}
@Test func sinVocesParaElIdiomaDetectadoSeLeeEnIngles() {
    #expect(ListeningLanguage.language(origin: "screen", kind: "understand",
                                       text: "Je suis désolée, je ne pourrai pas venir ce soir.",
                                       hasVoices: { $0 == "en" }) == "en")
}
