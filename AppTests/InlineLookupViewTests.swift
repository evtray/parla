import AppKit
import ParlaCore
import SwiftUI
import Synchronization
import Testing
@testable import Parla

private final class FakeExplainer: SelectionExplainer {
    private let received = Mutex<[LookupQuery]>([])
    let card: LookupCard
    init(_ card: LookupCard) { self.card = card }
    var queries: [LookupQuery] { received.withLock { $0 } }
    func explainSelection(_ query: LookupQuery) async throws -> LookupCard {
        received.withLock { $0.append(query) }
        return card
    }
}

private let newer = LookupCard(
    kind: .word, unit: "newer", lemma: "new", meaning: "más reciente",
    sentenceTranslation: "Producción no ha enviado nada más reciente al respecto.",
    inTranslation: "más reciente", warning: "No es «nuevo» sin más: compara con lo anterior.", level: "A2")

/// Una vista en el panel de verdad, con una consulta que no sale del Mac.
@MainActor
private final class Reading {
    let explainer: FakeExplainer
    let lookup: InlineLookup
    private var panel: FloatingPanel!

    private let suite: String?

    init(answer: LookupCard = newer, height: CGFloat = 500, suite: String? = nil,
         @ViewBuilder view: (InlineLookup) -> some View) {
        let explainer = FakeExplainer(answer)
        self.explainer = explainer
        self.suite = suite
        let study = StudyStore(modelContainer: try! Persistence.makeContainer(
            .init(isStoredInMemoryOnly: true)))
        let state = AppState(lookupKey: { "k" }, study: study, makeSelectionExplainer: { _ in explainer })
        lookup = InlineLookup(state: state)
        let content = view(lookup)
        panel = FloatingPanel(autosaveName: "ParlaPruebaConsulta") { content }
        panel.setFrame(NSRect(x: -5000, y: -5000, width: 420, height: height), display: true)
        panel.orderFrontRegardless()
        panel.contentView?.layoutSubtreeIfNeeded()
    }

    func close() {
        panel.close()
        panel.setFrameAutosaveName("")
        NSWindow.removeFrame(usingName: "ParlaPruebaConsulta")
        if let suite { UserDefaults.standard.removePersistentDomain(forName: suite) }
    }

    private func views<V: NSView>(_ type: V.Type, in view: NSView? = nil) -> [V] {
        guard let view = view ?? panel.contentView else { return [] }
        return ((view as? V).map { [$0] } ?? []) + view.subviews.flatMap { views(type, in: $0) }
    }

    /// Lo que responde al doble clic.
    var english: [String] { views(LookupTextView.self).map(\.string) }
    var scroll: NSScrollView? { views(NSScrollView.self).first }

    func doubleClick(_ word: String) throws {
        let view = try #require(views(LookupTextView.self).first { $0.string.contains(word) })
        let layout = try #require(view.layoutManager), container = try #require(view.textContainer)
        let glyphs = layout.glyphRange(forCharacterRange: (view.string as NSString).range(of: word),
                                       actualCharacterRange: nil)
        let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
        let point = view.convert(NSPoint(x: rect.midX, y: rect.midY), to: nil)
        for count in 1...2 {
            for type in [NSEvent.EventType.leftMouseUp, .leftMouseDown] {
                let event = try #require(NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                    context: nil, eventNumber: 0, clickCount: count, pressure: 1))
                if type == .leftMouseUp { NSApp.postEvent(event, atStart: false) } else { panel.sendEvent(event) }
            }
        }
    }

    /// Espera a la respuesta y a que la vista la coloque.
    func answered() async -> Bool {
        for _ in 0..<150 {
            if case .card(let card) = lookup.shown?.content, case .readyLookup = card.state {
                try? await Task.sleep(for: .milliseconds(350))
                panel.contentView?.layoutSubtreeIfNeeded()
                return true
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return false
    }
}

private let english = "The merge pause is still on. Production has sent nothing newer about it.\n\n1. Publish the code"
private let spanish = "La pausa sigue. Producción no ha enviado nada más reciente al respecto.\n\n1. Publica el código"

@MainActor
private func reading(_ kind: CaptureKind, source: String, result: String) -> Reading {
    let card = CardPresentation(capture: Capture(imageData: Data(), mediaType: "image/png", capturedAt: Date()))
    card.state = .readyCapture(CaptureCard(kind: kind, source: source, result: result, why: [], vocab: []))
    // Unas preferencias propias: la vista elegida en la Parla instalada no se toca.
    let suite = "ParlaPrueba-\(UUID().uuidString)"
    let interlinear = UserDefaults(suiteName: suite)!
    interlinear.set(CaptureLayout.interlinear.rawValue, forKey: Preferences.captureLayoutKey)
    return Reading(suite: suite) { lookup in
        RevealingScrollView {
            CaptureCardView(presentation: card, lookup: lookup, onRetry: {}, onReclassify: { _ in },
                            onHear: { _ in }, onDismiss: {})
        }
        .defaultAppStorage(interlinear)
    }
}

@Test @MainActor func enIntercaladoSoloElInglesRespondeAlDobleClic() async throws {
    let reading = reading(.understand, source: english, result: spanish)
    defer { reading.close() }
    #expect(reading.english == ["The merge pause is still on.", "Production has sent nothing newer about it.",
                                "Publish the code"])
    try reading.doubleClick("newer")
    #expect(await reading.answered())
    #expect(reading.lookup.shown?.place == .pair(block: 0, pair: 1))
    #expect(reading.explainer.queries.first?.context == "Production has sent nothing newer about it.")
}

@Test @MainActor func alTraducirElInglesEsElResultado() throws {
    let reading = reading(.translate, source: "La pausa sigue.", result: "The pause is still on.")
    defer { reading.close() }
    #expect(reading.english == ["The pause is still on."])
}

@Test @MainActor func enBloquesLaConsultaSaleDebajoDeSuBloque() async throws {
    let side = EnglishSide(origin: "screen", kind: CaptureKind.understand.rawValue)
    let reading = Reading { lookup in
        CaptureBlocksView(source: english, result: spanish, kind: .understand, side: side, lookup: lookup)
    }
    defer { reading.close() }
    #expect(reading.english.count == 2)
    try reading.doubleClick("Publish")
    #expect(await reading.answered())
    #expect(reading.lookup.shown?.place == .block(1, ofResult: false))
}

@Test @MainActor func enElHistorialElTituloRespondeAlDobleClic() async throws {
    let card = StoredCard(id: UUID(), source: "avísame si hay algo más reciente",
                          result: "Let me know if there is anything newer.", why: [], createdAt: Date(),
                          origin: "voice", kind: nil, vocab: [])
    let reading = Reading { lookup in
        HistoryDetail(card: card, lookup: lookup, onHear: {}, onCopy: {}, onToggleFavorite: {}, onDelete: {})
    }
    defer { reading.close() }
    #expect(reading.english == ["Let me know if there is anything newer."])
    try reading.doubleClick("newer")
    #expect(await reading.answered())
    #expect(reading.lookup.shown?.place == .title)
}

/// Al final de lo que se ve: sin moverse, la explicación saldría escondida.
@Test @MainActor func siLaConsultaNoCabeALaVistaElTextoSube() async throws {
    let lines = (1...12).map { "Line \($0) has nothing newer in it." }
    let blocks = lines.map { InterlinearBlock.paragraph([.init(source: $0, result: "Nada en la línea.")]) }
    let reading = Reading(height: 300) { lookup in
        RevealingScrollView {
            InterlinearView(blocks: blocks, sourceIsEnglish: true, resultIsEnglish: false, lookup: lookup)
        }
    }
    defer { reading.close() }
    let clip = try #require(reading.scroll?.contentView)
    let before = clip.bounds.minY
    try reading.doubleClick("Line 6")
    #expect(await reading.answered())
    #expect(clip.bounds.minY > before + 20)
    // La oración pulsada sigue a la vista, encima de su explicación.
    #expect(clip.bounds.minY < before + 6 * 50)
}

@Test @MainActor func laOracionSoloSeRepiteSiSuTraduccionNoEstaEncima() {
    let lookup = InlineLookup(state: AppState(lookupKey: { "k" }))
    func shows(_ translated: String?) -> Bool {
        InlineLookupSlot(lookup: lookup, place: .title, translated: translated).showsSentence
    }
    #expect(!shows("The pause is still on."))
    // Un párrafo entero: hay que decir cuál de sus oraciones es.
    #expect(shows("The pause is still on. Nothing newer."))
    #expect(shows(nil))
}
