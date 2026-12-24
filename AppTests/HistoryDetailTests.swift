import Testing
import Foundation
import ParlaCore
@testable import Parla

@Test func laEtiquetaDelDetalleLlevaOrigenFechaYHora() {
    let date = ISO8601DateFormatter().date(from: "2026-12-13T20:32:00Z")!
    let label = HistoryDetailHeader.label(origin: "voice", kind: nil, date: date,
                                          locale: Locale(identifier: "es_ES"),
                                          timeZone: TimeZone(identifier: "America/Guatemala")!)
    #expect(label == "VOZ · 13 DIC 2026 · 14:32")
}

@Test func laEtiquetaDeUnaCapturaLlevaSuCaso() {
    let label = HistoryDetailHeader.label(origin: "screen", kind: CaptureKind.translate.rawValue, date: .now)
    #expect(label.hasPrefix(CaptureKind.translate.title.uppercased() + " · "))
}

@Test func laInsigniaDeLaFilaEsElOrigen() {
    #expect(HistoryDetailHeader.badge(origin: "voice") == "VOZ")
    #expect(HistoryDetailHeader.badge(origin: "screen") == "CAPTURA")
    #expect(HistoryDetailHeader.badge(origin: "system") == "SUBTÍTULO")
}

@Test func laFechaDeLaFilaVaSinAnio() {
    let date = ISO8601DateFormatter().date(from: "2026-12-13T20:32:00Z")!
    let text = HistoryDetailHeader.rowDate(date, locale: Locale(identifier: "es_ES"),
                                           timeZone: TimeZone(identifier: "America/Guatemala")!)
    #expect(text == "13 DIC · 14:32")
}

@Test func laFechaVaEnEspanolAunqueLaMacEsteEnOtroIdioma() {
    // Sin `locale`: lo que usa la app.
    let date = ISO8601DateFormatter().date(from: "2026-12-13T20:32:00Z")!
    let guatemala = TimeZone(identifier: "America/Guatemala")!
    #expect(HistoryDetailHeader.label(origin: "voice", kind: nil, date: date, timeZone: guatemala)
            == "VOZ · 13 DIC 2026 · 14:32")
    #expect(HistoryDetailHeader.rowDate(date, timeZone: guatemala) == "13 DIC · 14:32")
}

private func card(origin: String, kind: CaptureKind? = nil, source: String, result: String) -> StoredCard {
    StoredCard(id: UUID(), source: source, result: result, why: [], createdAt: Date(),
               origin: origin, kind: kind?.rawValue, vocab: [])
}

@Test func unaFraseDeVozVaEnteraEnElTituloYSinBloques() {
    let voice = card(origin: "voice", source: "avísame", result: "Let me know.")
    #expect(!voice.showsCaptureBlocks)
    #expect(voice.detailTitle == "Let me know.")
}

@Test func unaCapturaCortaSinEstructuraVaComoUnaFrase() {
    let short = card(origin: "screen", kind: .understand, source: "Where is the **station**?",
                     result: "¿Dónde está la estación?")
    #expect(!short.showsCaptureBlocks)
    #expect(short.detailTitle == "Where is the station?")
}

@Test func unaCapturaConTablaVaEnBloquesYElTituloEsSuPrimeraLinea() {
    let table = card(origin: "screen", kind: .understand,
                     source: "# Rewards\n\n| Item | Count |\n|---|---|\n| Gold | 300 |",
                     result: "# Recompensas\n\n| Objeto | Cantidad |\n|---|---|\n| Oro | 300 |")
    #expect(table.showsCaptureBlocks)
    #expect(table.detailTitle == "Rewards")
}

@Test func unaCapturaLargaDeUnSoloParrafoVaEnBloques() {
    let long = String(repeating: "The quest giver waits by the old bridge. ", count: 8)
    let capture = card(origin: "screen", kind: .understand, source: long, result: "Largo.")
    #expect(capture.showsCaptureBlocks)
}

@Test func laFraseElegidaSeQuedaSoloSiSigueALaVista() {
    let a = UUID(), b = UUID()
    #expect(HistorySelection.surviving(a, visible: [a, b]) == a)
    #expect(HistorySelection.surviving(a, visible: [b]) == nil)
    #expect(HistorySelection.surviving(nil, visible: [a]) == nil)
}

@Test func unaCapturaLargaDeUnSoloParrafoTieneDeTituloSuPrimeraOracion() {
    let long = String(repeating: "The quest giver waits by the old bridge. ", count: 8)
    let capture = card(origin: "screen", kind: .understand, source: long, result: "Largo.")
    #expect(capture.detailTitle == "The quest giver waits by the old bridge.")
}

@Test func unaCapturaLargaSinPuntoSeCortaEnUnaPalabraConPuntosSuspensivos() {
    let long = String(repeating: "the quest giver waits by the old bridge and ", count: 8)
    let capture = card(origin: "screen", kind: .understand, source: long, result: "Largo.")
    let title = capture.detailTitle
    #expect(title.hasSuffix("…"))
    let cut = String(title.dropLast())
    #expect(cut.count <= 120)
    #expect(long.hasPrefix(cut))
    // Corta entre palabras: lo que sigue en el original es un espacio y el corte no termina en uno.
    #expect(long[long.index(long.startIndex, offsetBy: cut.count)] == " ")
    #expect(cut.last != " ")
}

@Test func unaPrimeraOracionMuyLargaTambienSeCorta() {
    let sentence = String(repeating: "word ", count: 60) + "end. Second sentence."
    let capture = card(origin: "screen", kind: .understand, source: sentence, result: "Largo.")
    #expect(capture.detailTitle.hasSuffix("…"))
    #expect(capture.detailTitle.count <= 121)
}

@Test func unaCapturaConEstructuraTieneDeTituloLaPrimeraOracionDeSuPrimeraLinea() {
    let list = card(origin: "screen", kind: .understand,
                    source: "Open the gate. Then talk to Mira.\n\n- Gold\n- Silver",
                    result: "Abre la puerta. Luego habla con Mira.\n\n- Oro\n- Plata")
    #expect(list.showsCaptureBlocks)
    #expect(list.detailTitle == "Open the gate.")
}
