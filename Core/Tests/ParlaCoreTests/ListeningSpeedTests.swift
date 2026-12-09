import Testing
@testable import ParlaCore

@Test func losPasosDeVelocidadYSusEtiquetas() {
    #expect(ListeningSpeed.allCases.map(\.label) == ["0.5×", "0.75×", "1×", "1.25×", "1.5×", "2×"])
}
@Test func aVelocidadNormalUsaElRitmoPorDefectoDeApple() {
    #expect(ListeningSpeed.x100.utteranceRate == 0.5)   // AVSpeechUtteranceDefaultSpeechRate
}
@Test func cadaPasoEsMasRapidoQueElAnterior() {
    let rates = ListeningSpeed.allCases.map(\.utteranceRate)
    #expect(rates == rates.sorted() && Set(rates).count == rates.count)
}
