import Testing
import Foundation
@testable import ParlaCore

private func range(of part: String, in text: String) throws -> Range<String.Index> {
    try #require(text.range(of: part))
}

@Test func laOracionQueContieneLaSeleccion() throws {
    let text = "We got your email. We will get back to you soon. Thanks!"
    #expect(SentenceContext.sentence(in: text, around: try range(of: "get back", in: text))
            == "We will get back to you soon.")
}

@Test func sinMasTextoQueLaSeleccionNoHayContexto() throws {
    let text = "went"
    #expect(SentenceContext.sentence(in: text, around: try range(of: "went", in: text)) == nil)
}

@Test func unaOracionLargaSeRecortaAlrededorDeLaSeleccion() throws {
    // Un terminal no pone puntos: 900 letras de palabras de cuatro y un hueco.
    let filler = Array(repeating: "word", count: 90).joined(separator: " ")
    let text = filler + " the deadline slipped " + filler
    let sentence = try #require(SentenceContext.sentence(
        in: text, around: try range(of: "deadline", in: text)))
    #expect(sentence.count <= SentenceContext.maxLength)
    #expect(sentence.contains("the deadline slipped"))
    // Ni empieza ni acaba a mitad de palabra: todo son palabras enteras.
    #expect(sentence.split(separator: " ").allSatisfy {
        ["word", "the", "deadline", "slipped"].contains(String($0))
    })
}

// MARK: - Desde líneas leídas en la pantalla

/// Líneas de terminal: de arriba abajo, 0,05 de alto, 0,01 de hueco y el mismo
/// margen izquierdo. Vision mide desde abajo, así que `y` baja línea a línea.
private func paragraph(_ texts: [String], top: CGFloat) -> [ReadLine] {
    texts.enumerated().map { index, text in
        ReadLine(text: text, box: CGRect(x: 0.1, y: top - CGFloat(index) * 0.06,
                                         width: 0.8, height: 0.05))
    }
}

@Test func laSeleccionEnUnaLineaDaSuOracion() {
    let lines = paragraph(["We looked at the logs this morning and",
                           "found the problem. The deploy went out",
                           "late because the build failed."], top: 0.8)
    #expect(SentenceContext.sentence(containing: "went", in: lines,
                                     near: CGPoint(x: 0.5, y: 0.765))
            == "The deploy went out late because the build failed.")
}

@Test func laSeleccionPartidaEntreDosLineasSeEncuentra() {
    let lines = paragraph(["Thanks for writing, we will get",
                           "back to you tomorrow."], top: 0.5)
    #expect(SentenceContext.sentence(containing: "get back", in: lines,
                                     near: CGPoint(x: 0.8, y: 0.52))
            == "Thanks for writing, we will get back to you tomorrow.")
}

@Test func dosAparicionesGanaLaMasCercanaAlPuntero() {
    let lines = paragraph(["The first issue is the login page."], top: 0.85)
        + paragraph(["Another issue showed up in the reports."], top: 0.3)
    #expect(SentenceContext.sentence(containing: "issue", in: lines,
                                     near: CGPoint(x: 0.4, y: 0.32))
            == "Another issue showed up in the reports.")
}

@Test func unHuecoGrandeSeparaParrafos() {
    // Sin punto al final de la primera: si se unieran, saldría en la oración.
    let lines = paragraph(["Status update for the team"], top: 0.8)
        + paragraph(["The build is green again."], top: 0.6)
    #expect(SentenceContext.sentence(containing: "green", in: lines,
                                     near: CGPoint(x: 0.4, y: 0.62))
            == "The build is green again.")
}

@Test func siNoApareceNoHayContexto() {
    let lines = paragraph(["Nothing to see here."], top: 0.5)
    #expect(SentenceContext.sentence(containing: "deadline", in: lines,
                                     near: CGPoint(x: 0.5, y: 0.5)) == nil)
}

@Test func sinDistinguirMayusculasNiEspacios() {
    let lines = paragraph(["Sure, we will get back to you."], top: 0.5)
    #expect(SentenceContext.sentence(containing: "Get  back", in: lines,
                                     near: CGPoint(x: 0.5, y: 0.52))
            == "Sure, we will get back to you.")
}
