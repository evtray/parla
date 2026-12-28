import AppKit
import ParlaCore
import SwiftUI
import Testing
@testable import Parla

/// El texto dentro del panel de verdad, que nunca es la ventana con foco, y lo
/// que se consulta al pulsarlo.
@MainActor
private final class Stage {
    @MainActor private final class Asked { var list: [(text: String, context: String?)] = [] }
    private let log = Asked()
    var asked: [(text: String, context: String?)] { log.list }
    private var panel: FloatingPanel!

    init(_ texts: [String], width: CGFloat = 380) {
        let log = log
        panel = FloatingPanel(autosaveName: "ParlaPruebaTexto") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(texts, id: \.self) { text in
                    EnglishText(text: AttributedString(text), font: .body, color: .texto) {
                        log.list.append(($0, $1))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(width: width, alignment: .leading)
        }
        // Fuera de la pantalla: el usuario puede estar delante.
        panel.setFrame(NSRect(x: -5000, y: -5000, width: 420, height: 300), display: true)
        panel.orderFrontRegardless()
        panel.contentView?.layoutSubtreeIfNeeded()
    }

    func close() {
        panel.close()
        // Los tests comparten las preferencias con la Parla instalada.
        panel.setFrameAutosaveName("")
        NSWindow.removeFrame(usingName: "ParlaPruebaTexto")
    }

    var textViews: [NSTextView] {
        func find(_ view: NSView) -> [NSTextView] {
            (view as? NSTextView).map { [$0] } ?? view.subviews.flatMap(find)
        }
        return (panel.contentView.map(find) ?? []).sorted { a, b in
            a.convert(a.bounds, to: nil).maxY > b.convert(b.bounds, to: nil).maxY
        }
    }

    /// Pulsa `clicks` veces seguidas en mitad de `word`, por la ventana, como el ratón.
    func click(_ word: String, times clicks: Int, in index: Int = 0,
               modifiers: NSEvent.ModifierFlags = []) throws {
        let views = textViews
        try #require(views.indices.contains(index))
        let point = try center(of: word, in: views[index])
        for count in 1...clicks {
            // El de soltar va antes a la cola: `mouseDown` no vuelve hasta encontrarlo.
            NSApp.postEvent(try event(.leftMouseUp, at: point, count, modifiers), atStart: false)
            panel.sendEvent(try event(.leftMouseDown, at: point, count, modifiers))
        }
    }

    /// Doble clic en `first` y, sin soltar, hasta `last`.
    func doubleClickAndDrag(from first: String, to last: String) throws {
        let view = try #require(textViews.first)
        let (start, end) = (try center(of: first, in: view), try center(of: last, in: view))
        try click(first, times: 1)
        NSApp.postEvent(try event(.leftMouseDragged, at: end, 2), atStart: false)
        NSApp.postEvent(try event(.leftMouseUp, at: end, 2), atStart: false)
        panel.sendEvent(try event(.leftMouseDown, at: start, 2))
    }

    /// Un arrastre normal: aprieta en la primera parada, pasa por las demás y
    /// suelta en la última. Cada parada es una letra: `("newer", 2)` es la «w».
    /// `hold`: cuánto se queda quieto el ratón antes de empezar a moverse.
    func drag(_ stops: (word: String, letter: Int)..., hold: TimeInterval = 0) throws {
        let view = try #require(textViews.first)
        let points = try stops.map { try center(of: $0.word, letter: $0.letter, in: view) }
        let (start, end) = (try #require(points.first), try #require(points.last))
        rest = try points.dropFirst().map { try event(.leftMouseDragged, at: $0, 1) }
            + [try event(.leftMouseUp, at: end, 1)]
        // `mouseDown` no vuelve hasta que se suelta: lo demás llega por un reloj
        // que corre mientras tanto.
        let timer = Timer(timeInterval: hold, repeats: false) { [self] _ in
            MainActor.assumeIsolated { postRest() }
        }
        if hold == 0 { postRest() } else { RunLoop.main.add(timer, forMode: .eventTracking) }
        panel.sendEvent(try event(.leftMouseDown, at: start, 1))
    }

    private var rest: [NSEvent] = []

    private func postRest() {
        rest.forEach { NSApp.postEvent($0, atStart: false) }
        rest = []
    }

    /// Lo que se ve marcado.
    var marked: String {
        textViews.first.map { ($0.string as NSString).substring(with: $0.selectedRange()) } ?? ""
    }

    /// Sin `letter`, el centro de la palabra entera.
    private func center(of word: String, letter: Int? = nil, in view: NSTextView) throws -> NSPoint {
        let layout = try #require(view.layoutManager), container = try #require(view.textContainer)
        var range = (view.string as NSString).range(of: word)
        try #require(range.location != NSNotFound)
        if let letter { range = NSRange(location: range.location + letter, length: 1) }
        let glyphs = layout.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        let rect = layout.boundingRect(forGlyphRange: glyphs, in: container)
        return view.convert(NSPoint(x: rect.midX + view.textContainerOrigin.x,
                                    y: rect.midY + view.textContainerOrigin.y), to: nil)
    }

    private func event(_ type: NSEvent.EventType, at point: NSPoint, _ clicks: Int,
                       _ modifiers: NSEvent.ModifierFlags = []) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: clicks,
            pressure: type == .leftMouseDown ? 1 : 0))
    }

    /// Un poco más que la espera por si llega un tercer clic.
    func settle() async { try? await Task.sleep(for: .milliseconds(400)) }
}

private let paragraph = "The merge pause is still on. Production has sent nothing newer about it."

@Test @MainActor func elDobleClicConsultaLaPalabraEnSuOracion() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.click("newer", times: 2)
    await stage.settle()
    #expect(stage.asked.map(\.text) == ["newer"])
    #expect(stage.asked.first?.context == "Production has sent nothing newer about it.")
}

@Test @MainActor func elTripleClicConsultaSoloLaOracion() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.click("newer", times: 3)
    await stage.settle()
    #expect(stage.asked.map(\.text) == ["Production has sent nothing newer about it."])
    #expect(stage.asked.first?.context == nil)
}

@Test @MainActor func dobleClicYArrastrarConsultaElTrozo() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.doubleClickAndDrag(from: "nothing", to: "newer")
    await stage.settle()
    #expect(stage.asked.map(\.text) == ["nothing newer"])
}

/// Sin doble clic: se arrastra como en cualquier app, y no hay que atinarle al
/// borde de las palabras.
@Test @MainActor func arrastrarConsultaLasPalabrasEnteras() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.drag(("has", 1), ("nothing", 3))
    #expect(stage.marked == "has sent nothing")
    #expect(stage.asked.map(\.text) == ["has sent nothing"])
    #expect(stage.asked.first?.context == "Production has sent nothing newer about it.")
}

@Test @MainActor func arrastrarHaciaAtrasTambienVale() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.drag(("nothing", 3), ("has", 1))
    #expect(stage.marked == "has sent nothing")
    #expect(stage.asked.map(\.text) == ["has sent nothing"])
}

/// Lo marcado sigue al ratón: si se pasa y vuelve, solo cuenta donde soltó.
@Test @MainActor func siElArrastreSePasaPuedeVolver() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.drag(("sent", 1), ("about", 2), ("nothing", 3))
    #expect(stage.asked.map(\.text) == ["sent nothing"])
    try stage.drag(("nothing", 3), ("about", 2), ("sent", 1))
    #expect(stage.asked.map(\.text) == ["sent nothing", "sent nothing"])
}

/// La palabra ya marcada es justo desde donde se quiere seguir. Si el ratón se
/// queda quieto un momento antes de moverse, macOS la tomaría para llevarla a otro sitio.
@Test(arguments: [0, 0.3]) @MainActor
func sePuedeArrastrarDesdeLaPalabraMarcada(hold: TimeInterval) async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.click("sent", times: 2)
    await stage.settle()
    try stage.drag(("sent", 1), ("newer", 3), hold: hold)
    #expect(stage.asked.map(\.text) == ["sent", "sent nothing newer"])
}

/// Soltar en el espacio de después no lo marca, y «isn't» no se parte.
@Test @MainActor func elArrastreAcabaDondeAcabaLaPalabra() async throws {
    let stage = Stage(["The migration isn't published yet."])
    defer { stage.close() }
    try stage.drag(("migration", 2), ("isn't", 1))
    #expect(stage.marked == "migration isn't")
    try stage.drag(("isn't", 1), ("published yet", 9))
    #expect(stage.marked == "isn't published")
}

@Test @MainActor func conMayusculasElClicAmpliaLoMarcado() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.click("has", times: 1)
    try stage.click("sent", times: 1, modifiers: .shift)
    #expect(stage.asked.map(\.text) == ["has sent"])
    // Hacia atrás, lo que ya estaba marcado se queda.
    try stage.click("nothing", times: 2)
    await stage.settle()
    try stage.click("has", times: 1, modifiers: .shift)
    #expect(stage.asked.map(\.text) == ["has sent", "nothing", "has sent nothing"])
}

/// La mano se mueve un poco al pulsar: eso no es arrastrar.
@Test @MainActor func unClicQueTiemblaNoConsultaNada() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.drag(("nothing", 2), ("nothing", 3))
    await stage.settle()
    #expect(stage.asked.isEmpty)
    #expect(stage.marked.isEmpty)
}

@Test @MainActor func unSoloClicNoConsultaNada() async throws {
    let stage = Stage([paragraph])
    defer { stage.close() }
    try stage.click("newer", times: 1)
    await stage.settle()
    #expect(stage.asked.isEmpty)
}

/// «isn't» partido en dos no se podría explicar.
@Test @MainActor func unaContraccionVaEntera() async throws {
    let stage = Stage(["The migration isn't published."])
    defer { stage.close() }
    try stage.click("isn't", times: 2)
    await stage.settle()
    #expect(stage.asked.map(\.text) == ["isn't"])
}

@Test @MainActor func unSignoOUnNumeroNoSeConsultan() async throws {
    let stage = Stage(["It takes 48 hours — or more."])
    defer { stage.close() }
    try stage.click("48", times: 2)
    await stage.settle()
    try stage.click("—", times: 2)
    await stage.settle()
    #expect(stage.asked.isEmpty)
}

/// La palabra marcada es la que se explica: solo puede haber una.
@Test @MainActor func pulsarOtroTextoDesmarcaElAnterior() async throws {
    let stage = Stage(["She went home.", "They came back."])
    defer { stage.close() }
    try stage.click("went", times: 2, in: 0)
    try stage.click("came", times: 2, in: 1)
    await stage.settle()
    let views = stage.textViews
    #expect(views[0].selectedRange().length == 0)
    #expect((views[1].string as NSString).substring(with: views[1].selectedRange()) == "came")
}

@Test @MainActor func elTextoBajaDeLineaYOcupaLoQueNecesita() throws {
    let wide = Stage([paragraph]), narrow = Stage([paragraph], width: 160)
    defer { wide.close(); narrow.close() }
    let one = try #require(wide.textViews.first).frame, many = try #require(narrow.textViews.first)
    #expect(many.frame.width <= 160)
    #expect(many.frame.height > one.height)
    let layout = try #require(many.layoutManager), container = try #require(many.textContainer)
    layout.ensureLayout(for: container)
    // Ni se corta la última línea ni sobra una vacía.
    #expect(abs(layout.usedRect(for: container).height - many.frame.height) <= 1)
}
