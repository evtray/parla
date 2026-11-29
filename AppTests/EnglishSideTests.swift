import Testing
import Foundation
import ParlaCore
@testable import Parla

private func card(origin: String, kind: String? = nil,
                  source: String = "original", result: String = "resultado") -> StoredCard {
    StoredCard(id: UUID(), source: source, result: result, why: [], createdAt: Date(),
               origin: origin, kind: kind, vocab: [])
}

@Test func enLaVozElInglesEsElResultado() {
    #expect(EnglishSide(origin: "voice", kind: nil) == .result)
}

@Test func enLosSubtitulosElInglesEsElOriginal() {
    #expect(EnglishSide(origin: "system", kind: nil) == .source)
}

@Test func enUnaCapturaDependeDelCaso() {
    #expect(EnglishSide(origin: "screen", kind: "understand") == .source)
    #expect(EnglishSide(origin: "screen", kind: "translate") == .result)
    #expect(EnglishSide(origin: "screen", kind: "correct") == .both)
    #expect(EnglishSide(origin: "screen", kind: "skip") == .source)
    #expect(EnglishSide(origin: "screen", kind: nil) == .source)
}

@Test func copiarElInglesDeUnaCorreccionCopiaLaVersionCorregida() {
    let corrected = card(origin: "screen", kind: "correct",
                         source: "I has a question", result: "I have a question")
    #expect(corrected.englishText == "I have a question")
    #expect(corrected.otherText == "I has a question")
}

@Test func copiarElInglesDeUnSubtituloCopiaElOriginal() {
    let line = card(origin: "system", source: "Welcome back", result: "Bienvenidos")
    #expect(line.englishText == "Welcome back")
    #expect(line.otherText == "Bienvenidos")
}

@Test func enLaVozElOtroLadoEsLoQueDijiste() {
    let spoken = card(origin: "voice", source: "me da igual", result: "I don't mind.")
    #expect(spoken.englishText == "I don't mind.")
    #expect(spoken.otherText == "me da igual")
}

private func capture(_ kind: CaptureKind) -> CaptureCard {
    CaptureCard(kind: kind, source: "original", result: "resultado", why: [], vocab: [])
}

@Test func escucharUnaCapturaLeeElLadoEnIngles() {
    #expect(capture(.understand).englishText == "original")
    #expect(capture(.translate).englishText == "resultado")
    // En una corrección se oye la versión corregida, no el borrador.
    #expect(capture(.correct).englishText == "resultado")
}

@Test func escucharUnaTablaNoLeeLosSimbolos() {
    let capture = CaptureCard(kind: .understand,
                              source: "| Plan | Price |\n|---|---|\n| Pro | $10 |",
                              result: "| Plan | Precio |\n|---|---|\n| Pro | 10 $ |",
                              why: [], vocab: [])
    #expect(capture.spokenText == "Plan, Price\nPro, $10")
}

@Test func laBusquedaEncuentraTextoConFormato() {
    let stored = card(origin: "screen", kind: "understand",
                      source: "- **Billed** annually", result: "- Facturado al año")
    #expect(stored.matches(search: "billed annually"))
    #expect(stored.plainSource == "Billed annually")
    #expect(!stored.matches(search: "monthly"))
}

@Test func soloLasCapturasPierdenElMarkdown() {
    // Un guion de diálogo en un subtítulo o un asterisco en la voz no son Markdown.
    let subtitle = card(origin: "system", source: "- What? - Nothing.", result: "- ¿Qué? - Nada.")
    #expect(subtitle.plainSource == "- What? - Nothing.")
    #expect(subtitle.matches(search: "- What?"))
    let voice = card(origin: "voice", source: "2*3*4", result: "2*3*4 is _big_")
    #expect(voice.plainResult == "2*3*4 is _big_")
}

@Test func laUltimaFraseDeUnaTablaNoMuestraTuberias() {
    let table = card(origin: "screen", kind: "understand",
                     source: "| Plan | Price |\n|---|---|\n| Pro | $10 |",
                     result: "| Plan | Precio |\n|---|---|\n| Pro | 10 $ |")
    #expect(table.plainEnglishText == "Plan, Price\nPro, $10")
    #expect(table.plainOtherText == "Plan, Precio\nPro, 10 $")
}

@Test func unParrafoConNegritaSePintaSinAsteriscos() {
    let attributed = MarkdownBlocks.attributed("The **Pro** plan")
    #expect(String(attributed.characters) == "The Pro plan")
}
