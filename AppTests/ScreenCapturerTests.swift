import Testing
import Foundation
import CoreGraphics
import AppKit
@testable import Parla

private final class Recorder: @unchecked Sendable {
    private let lock = NSLock()
    private var rects: [CGRect] = []
    var grabbed: [CGRect] { lock.withLock { rects } }
    func record(_ rect: CGRect) { lock.withLock { rects.append(rect) } }
}

@Test func sinPermisoNiSiquieraAbreLaSeleccion() async {
    let recorder = Recorder()
    let capturer = ScreenCapturer(hasPermission: { false },
                                  select: { CGRect(x: 0, y: 0, width: 10, height: 10) },
                                  grab: { recorder.record($0); return Data([1]) })
    await #expect(throws: ScreenCapturer.Failure.noPermission) {
        try await capturer.captureRegion()
    }
    #expect(recorder.grabbed.isEmpty)
}

@Test func cancelarLaSeleccionEsNil() async throws {
    let capturer = ScreenCapturer(hasPermission: { true }, select: { nil },
                                  grab: { _ in Data([1]) })
    #expect(try await capturer.captureRegion() == nil)
}

@Test func capturaElRectanguloElegido() async throws {
    let recorder = Recorder()
    let rect = CGRect(x: 10, y: 20, width: 300, height: 100)
    let capturer = ScreenCapturer(hasPermission: { true }, select: { rect },
                                  grab: { recorder.record($0); return Data([7]) })
    #expect(try await capturer.captureRegion() == Data([7]))
    #expect(recorder.grabbed == [rect])
}

@Test func pasaDeCoordenadasDeAppKitALasDeLaPantalla() {
    // AppKit mide desde abajo a la izquierda de la pantalla principal;
    // ScreenCaptureKit, desde arriba a la izquierda.
    let appKit = CGRect(x: 100, y: 200, width: 300, height: 50)
    #expect(ScreenCapturer.displaySpace(appKit, primaryHeight: 1000)
            == CGRect(x: 100, y: 750, width: 300, height: 50))
}

// MARK: - La capa de selección

@MainActor
private func escape(for window: NSWindow) -> NSEvent {
    NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                     windowNumber: window.windowNumber, context: nil,
                     characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}",
                     isARepeat: false, keyCode: 53)!
}

@Test @MainActor func cerrarLaCapaNoLaDejaViva() async throws {
    // Una ventana del tamaño de la pantalla por captura, para siempre, sería
    // una fuga: tras Esc, nadie puede seguir reteniendo la capa.
    let screen = try #require(NSScreen.main)
    var result: CGRect?? = .none
    weak var weakWindow: OverlayWindow?
    do {
        let window = OverlayWindow(screen: screen) { result = .some($0) }
        weakWindow = window
        window.keyDown(with: escape(for: window))
    }
    try await Task.sleep(for: .milliseconds(200))
    #expect(result == .some(nil))
    #expect(weakWindow == nil)
}

@Test @MainActor func laCapaNoActivaParla() throws {
    // Activar Parla trae al frente todas sus ventanas abiertas («Escuchar»,
    // Estudio) encima de lo que se quiere capturar. Un panel que no activa
    // recibe Esc y Enter sin eso.
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { _ in }
    #expect((window as NSWindow) is NSPanel)
    #expect(window.styleMask.contains(.nonactivatingPanel))
    #expect(window.canBecomeKey)
    #expect(!window.hidesOnDeactivate)
    window.keyDown(with: escape(for: window))
}

@Test @MainActor func laCapaAparecePorEncimaDeUnaAppAPantallaCompleta() throws {
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { _ in }
    #expect(window.collectionBehavior.contains(.fullScreenAuxiliary))
    #expect(window.collectionBehavior.contains(.canJoinAllSpaces))
    window.keyDown(with: escape(for: window))
}

@Test @MainActor func elPrimerClicYaEmpiezaElArrastre() {
    // Si la app aún no está activa, AppKit gasta el primer clic en activarla y
    // el arrastre no dibuja nada.
    #expect(SelectionView { _ in }.acceptsFirstMouse(for: nil))
}

@Test func laFotoSeSacaDeLaPantallaDondeEstaLaRegion() {
    let principal = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let lateral = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
    #expect(ScreenCapturer.displayIndex(for: CGRect(x: 1600, y: 100, width: 200, height: 80),
                                        among: [principal, lateral]) == 1)
    #expect(ScreenCapturer.displayIndex(for: CGRect(x: 100, y: 100, width: 200, height: 80),
                                        among: [principal, lateral]) == 0)
}

@Test func unaRegionACaballoVaALaPantallaQueTieneMasDeElla() {
    let principal = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let lateral = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
    #expect(ScreenCapturer.displayIndex(for: CGRect(x: 1400, y: 100, width: 200, height: 80),
                                        among: [principal, lateral]) == 1)
}

@Test func unaRegionFueraDeTodaPantallaNoTieneDondeSacarse() {
    #expect(ScreenCapturer.displayIndex(for: CGRect(x: 5000, y: 0, width: 10, height: 10),
                                        among: [CGRect(x: 0, y: 0, width: 1440, height: 900)]) == nil)
}

// MARK: - Confirmar antes de enviar

@MainActor
private func key(_ code: UInt16, for window: NSWindow) -> NSEvent {
    NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                     windowNumber: window.windowNumber, context: nil,
                     characters: "\r", charactersIgnoringModifiers: "\r",
                     isARepeat: false, keyCode: code)!
}

@MainActor
private func mouse(_ type: NSEvent.EventType, at point: CGPoint, in window: NSWindow) -> NSEvent {
    NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0,
                       windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                       clickCount: 1, pressure: 1)!
}

/// Arrastra de (100,100) a (300,200) en coordenadas de la ventana.
@MainActor
private func drag(in window: OverlayWindow) throws {
    let view = try #require(window.contentView as? SelectionView)
    view.mouseDown(with: mouse(.leftMouseDown, at: CGPoint(x: 100, y: 100), in: window))
    view.mouseDragged(with: mouse(.leftMouseDragged, at: CGPoint(x: 300, y: 200), in: window))
    view.mouseUp(with: mouse(.leftMouseUp, at: CGPoint(x: 300, y: 200), in: window))
}

@Test @MainActor func soltarNoCierraLaCapa() throws {
    var calls = 0
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { _ in calls += 1 }
    window.orderFront(nil)
    try drag(in: window)
    #expect(calls == 0)
    #expect(window.isVisible)
    window.keyDown(with: escape(for: window))
}

@Test @MainActor func elReturnConfirmaUnaSolaVez() throws {
    var results: [CGRect?] = []
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { results.append($0) }
    try drag(in: window)
    window.keyDown(with: key(36, for: window))
    window.keyDown(with: key(36, for: window))
    window.confirmFromBar()
    #expect(results.count == 1)
    #expect(results.first??.size == CGSize(width: 200, height: 100))
}

@Test @MainActor func elEnterDelTecladoNumericoTambienConfirma() throws {
    var results: [CGRect?] = []
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { results.append($0) }
    try drag(in: window)
    window.keyDown(with: key(76, for: window))
    #expect(results.count == 1)
    #expect(results.first??.size == CGSize(width: 200, height: 100))
}

@Test @MainActor func elReturnSinRecuadroNoCierraLaCapa() throws {
    var calls = 0
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { _ in calls += 1 }
    window.keyDown(with: key(36, for: window))
    #expect(calls == 0)
    window.keyDown(with: escape(for: window))
}

@Test @MainActor func escTrasSeleccionarCancela() throws {
    var results: [CGRect?] = []
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { results.append($0) }
    try drag(in: window)
    window.keyDown(with: escape(for: window))
    #expect(results == [nil])
}

@Test @MainActor func laBarraApareceTrasSoltarYNoEmpiezaUnArrastre() throws {
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { _ in }
    #expect(window.confirmBarFrame == nil)
    try drag(in: window)
    let frame = try #require(window.confirmBarFrame)
    let view = try #require(window.contentView as? SelectionView)
    let hit = view.hitTest(CGPoint(x: frame.midX, y: frame.midY))
    #expect(hit != nil)
    #expect(hit !== view)
    window.keyDown(with: escape(for: window))
}

@Test @MainActor func conLaBarraALaVistaLaCapaTampocoQuedaViva() async throws {
    // La barra llama a la ventana: si la retuviera, cada captura dejaría una
    // capa del tamaño de la pantalla viva para siempre.
    weak var weakWindow: OverlayWindow?
    do {
        let window = OverlayWindow(screen: try #require(NSScreen.main)) { _ in }
        weakWindow = window
        try drag(in: window)
        #expect(window.confirmBarFrame != nil)
        window.keyDown(with: escape(for: window))
    }
    try await Task.sleep(for: .milliseconds(200))
    #expect(weakWindow == nil)
}

@Test @MainActor func elReturnAMitadDeRehacerNoEnviaElRecuadroViejo() throws {
    var calls = 0
    let window = OverlayWindow(screen: try #require(NSScreen.main)) { _ in calls += 1 }
    let view = try #require(window.contentView as? SelectionView)
    try drag(in: window)
    view.mouseDown(with: mouse(.leftMouseDown, at: CGPoint(x: 400, y: 400), in: window))
    window.keyDown(with: key(36, for: window))
    #expect(calls == 0)
    window.keyDown(with: escape(for: window))
}
