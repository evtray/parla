import Testing
import Foundation
import ParlaCore
@testable import Parla

@MainActor
private func capture(at seconds: TimeInterval) -> CardPresentation {
    CardPresentation(capture: Capture(imageData: Data(), mediaType: "image/png",
                                      capturedAt: Date(timeIntervalSince1970: seconds)))
}

@Test @MainActor func laCapturaNuevaLlegaAbiertaYPliegaLasAnteriores() {
    let state = AppState()
    defer { state.hidePanel() }
    let first = capture(at: 10)
    let second = capture(at: 20)
    state.present(first)
    state.present(second)
    #expect(!first.isExpanded)
    #expect(second.isExpanded)
}

@Test @MainActor func quitarUnaTarjetaLaSacaDelPanel() {
    let state = AppState()
    defer { state.hidePanel() }
    let first = capture(at: 10)
    let second = capture(at: 20)
    state.present(first)
    state.present(second)
    state.dismissCard(first)
    #expect(state.visibleCards.map(\.id) == [second.id])
}

@Test @MainActor func laFilaPlegadaEnseñaElOriginalEnUnaLinea() {
    let card = capture(at: 10)
    card.state = .readyCapture(CaptureCard(
        kind: .understand,
        source: "## Reset your password\n\n1. Open **Settings**.\n2. Click Account.",
        result: "", why: [], vocab: []))
    #expect(card.foldedPreview == "Reset your password Open Settings. Click Account.")
}

@Test @MainActor func laFilaPlegadaDeUnaCapturaSinTextoLoDice() {
    let card = capture(at: 10)
    card.state = .readyCapture(CaptureCard(kind: .skip, source: "", result: "",
                                           why: [], vocab: []))
    #expect(card.foldedPreview == "No encontré texto en la captura.")
}

@MainActor
private func lookup(at seconds: TimeInterval, _ selection: String = "went") -> CardPresentation {
    CardPresentation(lookup: LookupQuery(selection: selection,
                                         askedAt: Date(timeIntervalSince1970: seconds)))
}

@Test @MainActor func capturasYConsultasSePlieganJuntas() {
    let state = AppState()
    defer { state.hidePanel() }
    let first = capture(at: 10)
    let second = lookup(at: 20)
    state.present(first)
    state.present(second)
    #expect(!first.isExpanded)
    #expect(second.isExpanded)
    let third = capture(at: 30)
    state.present(third)
    #expect(!second.isExpanded)
    #expect(third.isExpanded)
}

@Test @MainActor func elTopeDeDiezCuentaCapturasYConsultas() {
    let cards = (0..<7).map { capture(at: Double($0)) } + (7..<13).map { lookup(at: Double($0)) }
    let visible = AppState.mostRecent(cards)
    #expect(visible.count == 10)
    #expect(visible.first?.id == cards.last?.id)
    #expect(visible.filter { $0.lookup != nil }.count == 6)
}

@Test @MainActor func laConsultaPlegadaEnsenaLaUnidadYSuGlosa() {
    let card = lookup(at: 10, "get\n back")
    #expect(card.foldedPreview == "get back")
    card.state = .readyLookup(LookupCard(kind: .word, unit: "get back to", meaning: "responderle a alguien"))
    #expect(card.foldedPreview == "get back to — responderle a alguien")
}

@Test @MainActor func laConsultaPlegadaSinGlosaUnicaEnsenaLasAcepciones() {
    let card = lookup(at: 10, "issue")
    card.state = .readyLookup(LookupCard(kind: .word, unit: "issue", meanings: ["problema", "tema, asunto"]))
    #expect(card.foldedPreview == "issue — problema · tema, asunto")
}

@Test @MainActor func laOracionPlegadaEnsenaSuTraduccion() {
    let card = lookup(at: 10, "I'll look into it.")
    card.state = .readyLookup(LookupCard(kind: .sentence, unit: "I'll look into it.",
                                         sentenceTranslation: "Lo reviso."))
    #expect(card.foldedPreview == "I'll look into it. — Lo reviso.")
}

@Test @MainActor func laConsultaPlegadaSinNadaQueExplicarLoDice() {
    let card = lookup(at: 10, "src/index.ts")
    card.state = .readyLookup(LookupCard(kind: .skip, unit: ""))
    #expect(card.foldedPreview == "No hay nada que explicar aquí.")
}
