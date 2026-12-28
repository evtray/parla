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

private func line(_ text: String, x: CGFloat = 0.1, y: CGFloat, width: CGFloat = 0.8) -> ReadLine {
    ReadLine(text: text, box: CGRect(x: x, y: y, width: width, height: 0.05))
}

/// El centro de una línea larga queda lejos aunque el puntero esté encima de la
/// palabra: manda la línea donde está el puntero.
@Test func laLineaDelPunteroGanaAunqueHayaUnaCortaCerca() {
    let lines = [line("They will charge you.", y: 0.56, width: 0.25),
                 line("Who is in charge of the deploy this week and the next one?", y: 0.5)]
    #expect(SentenceContext.sentence(containing: "charge", in: lines, near: CGPoint(x: 0.25, y: 0.52))
            == "Who is in charge of the deploy this week and the next one?")
}

@Test func laSeleccionSoloValeComoPalabraEntera() {
    let above = [line("Start with the docs.", y: 0.56), line("Then send it today.", y: 0.5)]
    #expect(SentenceContext.sentence(containing: "it", in: above, near: CGPoint(x: 0.3, y: 0.555))
            == "Then send it today.")
    let same = [line("The goal is clear. We go live on Monday.", y: 0.5)]
    #expect(SentenceContext.sentence(containing: "go", in: same, near: CGPoint(x: 0.55, y: 0.52))
            == "We go live on Monday.")
}

@Test func dosVecesEnLaMismaLineaGanaLaDelPuntero() {
    let lines = [line("The issue is old. This issue is new.", y: 0.5)]
    #expect(SentenceContext.sentence(containing: "issue", in: lines, near: CGPoint(x: 0.65, y: 0.52))
            == "This issue is new.")
    #expect(SentenceContext.sentence(containing: "issue", in: lines, near: CGPoint(x: 0.2, y: 0.52))
            == "The issue is old.")
}

/// Seleccionó con el teclado y el puntero estaba en otra parte.
@Test func conElPunteroLejosNoHayContexto() {
    let lines = [line("The deadline slipped again.", y: 0.1)]
    #expect(SentenceContext.sentence(containing: "deadline", in: lines,
                                     near: CGPoint(x: 0.5, y: 0.9)) == nil)
}

/// Una barra lateral a la altura del párrafo, como la de Orca.
@Test func unaBarraLateralNoParteElParrafo() {
    let sidebar = [line("Workspaces", x: 0.02, y: 0.53, width: 0.2),
                   line("Settings", x: 0.02, y: 0.47, width: 0.2)]
    let text = [line("Thanks for writing, we will get", x: 0.35, y: 0.5, width: 0.6),
                line("back to you tomorrow about the", x: 0.35, y: 0.44, width: 0.6),
                line("invoice.", x: 0.35, y: 0.38, width: 0.15)]
    let whole = "Thanks for writing, we will get back to you tomorrow about the invoice."
    #expect(SentenceContext.sentence(containing: "tomorrow", in: sidebar + text,
                                     near: CGPoint(x: 0.7, y: 0.46)) == whole)
    #expect(SentenceContext.sentence(containing: "get back", in: sidebar + text,
                                     near: CGPoint(x: 0.9, y: 0.52)) == whole)
}

/// Un punto anidado, con otro margen, sí separa a los dos de fuera.
@Test func unaLineaSangradaEnMedioSiSepara() {
    let lines = [line("Update the docs", y: 0.5), line("only the public ones", x: 0.2, y: 0.44, width: 0.5),
                 line("Ship the fix.", y: 0.38)]
    #expect(SentenceContext.sentence(containing: "fix", in: lines, near: CGPoint(x: 0.4, y: 0.4))
            == "Ship the fix.")
}

// MARK: - Desde un párrafo que da la app

private let repeated = "They charge a fee. Who is in charge today?"

@Test func laSeleccionRepetidaUsaSuPosicion() {
    #expect(SentenceContext.sentence(in: repeated, selection: "charge", offset: 29) == "Who is in charge today?")
    #expect(SentenceContext.sentence(in: repeated, selection: "charge", offset: 5) == "They charge a fee.")
}

@Test func repetidaYSinPosicionNoSeAdivina() {
    #expect(SentenceContext.sentence(in: repeated, selection: "charge", offset: nil) == nil)
    #expect(SentenceContext.sentence(in: repeated, selection: "fee", offset: nil) == "They charge a fee.")
    #expect(SentenceContext.sentence(in: repeated, selection: "invoice", offset: 3) == nil)
}

// MARK: - La oración entera, para consultarla

@Test func laOracionEnteraSaleSinLosEspaciosDeAlrededor() throws {
    let text = "We got your email. We will get back to you soon. Thanks!"
    let sentence = SentenceContext.sentenceRange(in: text, around: try range(of: "back", in: text))
    #expect(text[sentence] == "We will get back to you soon.")
}

/// El tope de letras es para el contexto: lo que se consulta no se recorta.
@Test func laOracionEnteraNoSeRecorta() throws {
    let filler = Array(repeating: "word", count: 90).joined(separator: " ")
    let text = filler + " the deadline slipped " + filler
    #expect(SentenceContext.sentenceRange(in: text, around: try range(of: "deadline", in: text))
            == text.startIndex..<text.endIndex)
}

/// Un triple clic llega como un punto, sin letras: dentro, al final o en un texto vacío.
@Test func deUnPuntoSaleLaOracionDondeEsta() throws {
    let text = "We got your email. We will get back to you soon."
    let inside = try range(of: "back", in: text).lowerBound
    #expect(text[SentenceContext.sentenceRange(in: text, around: inside..<inside)]
            == "We will get back to you soon.")
    #expect(text[SentenceContext.sentenceRange(in: text, around: text.endIndex..<text.endIndex)]
            == "We will get back to you soon.")
    #expect(SentenceContext.sentenceRange(in: "", around: "".startIndex..<"".endIndex).isEmpty)
}
