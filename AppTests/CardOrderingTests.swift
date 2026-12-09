import Testing
import Foundation
import ParlaCore
@testable import Parla

@MainActor
private func presentation(_ text: String, at seconds: TimeInterval) -> CardPresentation {
    CardPresentation(utterance: Utterance(text: text,
                                          startedAt: Date(timeIntervalSince1970: seconds)))
}

@Test @MainActor func laMasRecienteVaPrimero() {
    let cards = [presentation("primera", at: 10),
                 presentation("segunda", at: 20),
                 presentation("tercera", at: 30)]
    #expect(AppState.mostRecent(cards).map(\.utterance?.text)
            == ["tercera", "segunda", "primera"])
}

@Test @MainActor func ordenaPorCuandoSeDijoNoPorCuandoLlego() {
    // Las llamadas a la API se resuelven desordenadas: si la frase antigua
    // vuelve más tarde, no debe colarse arriba.
    let cards = [presentation("tardía pero antigua", at: 10),
                 presentation("reciente", at: 50)]
    #expect(AppState.mostRecent(cards).first?.utterance?.text == "reciente")
}

@Test @MainActor func recortaALasTresMasRecientes() {
    let cards = (1...6).map { presentation("f\($0)", at: TimeInterval($0)) }
    let visible = AppState.mostRecent(cards)
    #expect(visible.count == 3)
    #expect(visible.map(\.utterance?.text) == ["f6", "f5", "f4"])
}

@Test @MainActor func mezclaVozYCapturasPorFecha() {
    let voice = presentation("voz", at: 10)
    let older = presentation("vieja", at: 5)
    let capture = CardPresentation(capture: Capture(imageData: Data(), mediaType: "image/png",
                                                    capturedAt: Date(timeIntervalSince1970: 20)))
    #expect(AppState.mostRecent([voice, capture, older]).map(\.id)
            == [capture.id, voice.id, older.id])
}

@MainActor
private func capture(at seconds: TimeInterval) -> CardPresentation {
    CardPresentation(capture: Capture(imageData: Data(), mediaType: "image/png",
                                      capturedAt: Date(timeIntervalSince1970: seconds)))
}

@Test @MainActor func lasCapturasSeQuedanHastaDiez() {
    // Plegadas ocupan una línea: el panel guarda más para poder volver a ellas.
    let cards = (1...12).map { capture(at: TimeInterval($0)) }
    let visible = AppState.mostRecent(cards)
    #expect(visible.count == 10)
    #expect(visible.first?.id == cards.last?.id)
}

@Test @MainActor func laVozSigueEnTresAunqueHayaCapturas() {
    let voice = (1...5).map { presentation("f\($0)", at: TimeInterval($0)) }
    let captures = (6...9).map { capture(at: TimeInterval($0)) }
    let visible = AppState.mostRecent(voice + captures)
    #expect(visible.filter { $0.capture == nil }.map(\.utterance?.text) == ["f5", "f4", "f3"])
    #expect(visible.filter { $0.capture != nil }.count == 4)
}
