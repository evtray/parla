import AppKit
import ParlaCore
import SwiftUI
import Testing
@testable import Parla

@MainActor
private func eventually(_ condition: @MainActor () -> Bool) async -> Bool {
    for _ in 0..<200 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}

@MainActor
private func makeState(_ bench: ReviewBench, key: String? = "k") -> AppState {
    AppState(lookupKey: { key }, study: bench.store, review: bench.session())
}

@MainActor
private func lookup(_ text: String) -> CardPresentation {
    CardPresentation(lookup: LookupQuery(selection: text, context: nil, appName: "Orca"))
}

@Test @MainActor func elRepasoSaleAlUsarElPanel() async throws {
    let bench = try ReviewBench(["one", "two"])
    let state = makeState(bench)
    defer { state.hidePanel() }
    #expect(!state.review.isVisible)
    state.present(lookup("went"))
    #expect(await eventually { state.review.isVisible })
    // Plegado: lo que se pidió es la tarjeta.
    #expect(!state.review.isOpen)
}

@Test @MainActor func unaTarjetaNuevaPliegaElRepaso() async throws {
    let bench = try ReviewBench(["one"])
    let state = makeState(bench)
    defer { state.hidePanel() }
    await state.review.refresh()
    state.startReview()
    #expect(state.isPanelOpen)
    #expect(state.review.isOpen)
    state.present(lookup("went"))
    #expect(!state.review.isOpen)
    #expect(state.review.isVisible)
}

@Test @MainActor func quitarUnaTarjetaNoCierraElPanelARepasoAbierto() async throws {
    let bench = try ReviewBench(["one"])
    let state = makeState(bench)
    defer { state.hidePanel() }
    let card = lookup("went")
    state.present(card)
    await state.review.refresh()
    state.startReview()
    state.dismissCard(card)
    #expect(state.isPanelOpen)
    state.dismissReview()
    #expect(!state.isPanelOpen)
}

/// Plegado no es motivo para dejar el panel abierto.
@Test @MainActor func elRepasoPlegadoNoRetieneElPanel() async throws {
    let bench = try ReviewBench(["one"])
    let state = makeState(bench)
    defer { state.hidePanel() }
    let card = lookup("went")
    state.present(card)
    await state.review.refresh()
    state.dismissCard(card)
    #expect(!state.isPanelOpen)
}

@Test @MainActor func quitarElRepasoNoSeLlevaUnAvisoSinLeer() async throws {
    let bench = try ReviewBench(["one"])
    let state = makeState(bench, key: nil)
    defer { state.hidePanel() }
    state.lookUpSelection()
    #expect(state.setupError != nil)
    await state.review.refresh()
    state.startReview()
    state.dismissReview()
    #expect(state.isPanelOpen)
}

@Test @MainActor func cerrarElPanelPliegaElRepaso() async throws {
    let bench = try ReviewBench(["one"])
    let state = makeState(bench)
    await state.review.refresh()
    state.startReview()
    state.hidePanel()
    #expect(!state.review.isOpen)
}

// MARK: - Textos

@Test func laPreguntaMarcaLaPalabraEnSuOracion() {
    let prompt = ReviewPrompt(id: UUID(), unit: "get back to", meaning: "responderle a alguien",
                              sentence: "We will get back to you.", translation: "", warning: "")
    #expect(ReviewText.title(prompt) == nil)
    let marked = ReviewText.sentence(prompt).map { text in
        text.runs.filter { $0.underlineStyle != nil }.map { String(text[$0.range].characters) }
    }
    #expect(marked == ["get back to"])
}

/// «look it up»: sin la palabra arriba no se sabría qué se pregunta.
@Test func siElBloqueVaPartidoSeDiceCualEs() {
    let split = ReviewPrompt(id: UUID(), unit: "look up", meaning: "buscar", sentence: "Look it up first.",
                             translation: "", warning: "")
    #expect(ReviewText.title(split) == "look up")
    #expect(ReviewText.sentence(split).map { String($0.characters) } == "Look it up first.")
    let alone = ReviewPrompt(id: UUID(), unit: "issue", meaning: "problema", sentence: nil, translation: "",
                             warning: "")
    #expect(ReviewText.title(alone) == "issue")
    #expect(ReviewText.sentence(alone) == nil)
}

@Test func losTextosDelRepasoEnSingularYPlural() {
    #expect(ReviewText.folded(remaining: 1) == "1 por repasar")
    #expect(ReviewText.menu(remaining: 5) == "Repasar lo guardado · 5")
    #expect(ReviewText.finished(1) == "Listo por hoy. Repasaste 1.")
    #expect(ReviewText.finished(5) == "Listo por hoy. Repasaste 5.")
}

// MARK: - A la vista

/// El panel bajado hasta el fondo de varias tarjetas: abrir el repaso, que va
/// arriba, tiene que enseñarlo.
@Test @MainActor func abrirElRepasoLoTraeALaVista() async throws {
    let bench = try ReviewBench(["one"])
    let state = makeState(bench)
    defer { state.hidePanel() }
    for text in ["went", "issue", "release", "update", "look into"] { state.present(lookup(text)) }
    for card in state.cards { card.isExpanded = true }
    await state.review.refresh()

    let panel = FloatingPanel(autosaveName: "ParlaPruebaRepaso") { PanelView(state: state) }
    panel.setFrame(NSRect(x: -5000, y: -5000, width: 420, height: 300), display: true)
    panel.orderFrontRegardless()
    defer {
        panel.close()
        panel.setFrameAutosaveName("")
        NSWindow.removeFrame(usingName: "ParlaPruebaRepaso")
    }
    func scrollView(in view: NSView?) -> NSScrollView? {
        guard let view else { return nil }
        return view as? NSScrollView ?? view.subviews.lazy.compactMap { scrollView(in: $0) }.first
    }
    #expect(await eventually { (scrollView(in: panel.contentView)?.documentView?.frame.height ?? 0) > 500 })
    let scroll = try #require(scrollView(in: panel.contentView))
    let document = try #require(scroll.documentView)
    scroll.contentView.scroll(to: NSPoint(x: 0, y: document.frame.height - scroll.contentView.bounds.height))
    scroll.reflectScrolledClipView(scroll.contentView)
    #expect(scroll.contentView.bounds.minY > 200)

    state.startReview()
    #expect(await eventually { scroll.contentView.bounds.minY < 20 })
}
