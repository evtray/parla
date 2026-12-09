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
    state.present(capture: first)
    state.present(capture: second)
    #expect(!first.isExpanded)
    #expect(second.isExpanded)
}

@Test @MainActor func quitarUnaTarjetaLaSacaDelPanel() {
    let state = AppState()
    defer { state.hidePanel() }
    let first = capture(at: 10)
    let second = capture(at: 20)
    state.present(capture: first)
    state.present(capture: second)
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
