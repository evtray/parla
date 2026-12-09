import Testing
import Foundation
@testable import ParlaCore

@Test func laTarjetaDeCapturaSeDecodificaDelEsquema() throws {
    let json = #"{"kind":"understand","source":"Heads up","target":"Ojo","#
        + #""why":["x"],"vocab":[{"term":"heads up","meaning":"ojo"}]}"#
    let card = try JSONDecoder().decode(CaptureCard.self, from: Data(json.utf8))
    #expect(card.kind == .understand)
    #expect(card.result == "Ojo")
    #expect(card.vocab.first?.term == "heads up")
}

@Test func unCasoDesconocidoNoSeDecodifica() {
    // Si el modelo inventara un caso, la tarjeta no puede pintarse: mejor fallar
    // aquí que mostrar algo sin etiqueta.
    let json = #"{"kind":"summarize","source":"","target":"","why":[],"vocab":[]}"#
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(CaptureCard.self, from: Data(json.utf8))
    }
}

@Test func losCasosVanEnElOrdenDelEsquema() {
    #expect(CaptureKind.allCases.map(\.rawValue)
            == ["understand", "correct", "translate", "skip"])
}

@Test func elPromptDeCapturaEsLoBastanteLargoParaCachearse() {
    // Mismo margen que el de la voz: muy por encima del mínimo cacheable.
    #expect(CaptureSystemPrompt.text.count > 4000)
}

@Test func elPromptDeCapturaNombraLosCuatroCasos() {
    for kind in CaptureKind.allCases {
        #expect(CaptureSystemPrompt.text.contains(kind.rawValue))
    }
}

@Test func elPromptDeCapturaPideConservarLaEstructura() {
    let text = CaptureSystemPrompt.text
    #expect(text.contains("ESTRUCTURA"))
    #expect(text.contains("|---|"))       // trae un ejemplo con tabla
    #expect(text.contains("\n- "))        // y uno con lista
}

@Test func elPromptDeCapturaPideCadaParrafoEnUnaLinea() {
    // Si no, el modelo copia los saltos de línea visuales de una columna estrecha.
    #expect(CaptureSystemPrompt.text.contains("en una sola línea"))
}

@Test func elPromptPideLasMismasOracionesAlTraducir() {
    // La vista intercalada empareja oración con oración: si el modelo junta
    // o parte oraciones, el bloque cae al párrafo entero.
    let text = CaptureSystemPrompt.text
    #expect(text.contains("las mismas oraciones que source"))
    #expect(text.contains("En understand, dentro de cada párrafo"))
}

@Test func enTranslateElInglesNaturalPuedePartirOraciones() {
    // El inglés de translate es el que Edwin manda: si suena mejor partido,
    // se parte, y la vista intercalada cae a ese párrafo entero.
    #expect(CaptureSystemPrompt.text.contains("salvo que el inglés natural"))
}
