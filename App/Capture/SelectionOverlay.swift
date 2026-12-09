import AppKit
import SwiftUI

/// Una capa sobre la pantalla del ratón para arrastrar un rectángulo. Existe
/// porque `screencapture -i` no funciona dentro del sandbox (sonda de la Task 1).
@MainActor
enum SelectionOverlay {

    /// El rectángulo en coordenadas globales de AppKit, o `nil` si el usuario
    /// canceló. Soltar el ratón no termina: el recuadro se confirma con Enter o
    /// «Traducir», y arrastrar otra vez lo rehace.
    static func selectRegion() async -> CGRect? {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
                ?? NSScreen.main
        else { return nil }

        // Parla no se activa: la capa es un panel que recibe Esc y Enter sin
        // eso, así que la app en uso sigue con el foco y las otras ventanas de
        // Parla («Escuchar», Estudio) se quedan donde estaban, detrás.
        return await withCheckedContinuation { continuation in
            let window = OverlayWindow(screen: screen) { rect in
                continuation.resume(returning: rect)
            }
            window.makeKeyAndOrderFront(nil)
            NSCursor.crosshair.push()
        }
    }
}

/// Un panel que no activa la app: activar Parla traería al frente todas sus
/// ventanas abiertas, encima de lo que se quiere capturar.
final class OverlayWindow: NSPanel {
    private let finish: (CGRect?) -> Void
    private var finished = false
    private var selection = RegionSelection()
    private var bar: NSHostingView<ConfirmBar>?

    init(screen: NSScreen, finish: @escaping (CGRect?) -> Void) {
        self.finish = finish
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        // Un panel se esconde al desactivarse la app por defecto; esta capa
        // nunca la activa, y no debe desaparecer a medias.
        hidesOnDeactivate = false
        level = .screenSaver
        isOpaque = false
        backgroundColor = NSColor.black.withAlphaComponent(0.15)
        // Sin esto, sobre un vídeo a pantalla completa macOS cambia de
        // escritorio en vez de poner la capa encima.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        // Con ARC, `true` haría que `close()` soltara una vez de más. Sin
        // retener la ventana en otro sitio, `orderOut` basta para que se libere.
        isReleasedWhenClosed = false
        contentView = SelectionView(
            onStart: { [weak self] in self?.dragBegan() },
            onEnd: { [weak self] rect in self?.dragEnded(rect) })
    }

    override var canBecomeKey: Bool { true }

    /// Dónde está la barra de confirmar, en coordenadas de la capa; `nil` si no
    /// está a la vista.
    var confirmBarFrame: NSRect? {
        guard let bar, !bar.isHidden else { return nil }
        return bar.frame
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: handle(selection.cancel())                    // Esc
        case 36, 76: handle(selection.confirm())               // Return y Enter
        default: super.keyDown(with: event)
        }
    }

    /// El botón «Traducir».
    func confirmFromBar() { handle(selection.confirm()) }

    private func dragBegan() {
        selection.dragBegan()
        bar?.isHidden = true
    }

    private func dragEnded(_ rect: CGRect?) {
        handle(selection.dragEnded(rect))
    }

    private func handle(_ outcome: RegionSelection.Outcome) {
        switch outcome {
        case .keepOpen: showRegion()
        case .finish(let rect): complete(rect)
        }
    }

    /// El recuadro queda dibujado y la barra, junto a él.
    private func showRegion() {
        guard let view = contentView as? SelectionView else { return }
        view.region = selection.region
        guard let region = selection.region else {
            bar?.isHidden = true
            return
        }
        let bar = self.bar ?? makeBar(in: view)
        let size = bar.fittingSize
        let origin = RegionSelection.barOrigin(for: region, barSize: size, in: view.bounds)
        bar.frame = NSRect(origin: origin, size: size)
        bar.isHidden = false
    }

    private func makeBar(in view: NSView) -> NSHostingView<ConfirmBar> {
        let bar = NSHostingView(rootView: ConfirmBar(
            onConfirm: { [weak self] in self?.confirmFromBar() },
            onCancel: { [weak self] in self.map { $0.handle($0.selection.cancel()) } }))
        view.addSubview(bar)
        self.bar = bar
        return bar
    }

    private func complete(_ local: CGRect?) {
        guard !finished else { return }
        finished = true
        NSCursor.pop()
        orderOut(nil)
        finish(local.map { convertToScreen($0) })
    }
}

final class SelectionView: NSView {
    private let onStart: () -> Void
    private let onEnd: (CGRect?) -> Void
    private var start: CGPoint?
    private var current: CGPoint?

    /// El recuadro elegido, que se sigue viendo hasta confirmar o rehacer.
    var region: CGRect? {
        didSet { needsDisplay = true }
    }

    init(onStart: @escaping () -> Void = {}, onEnd: @escaping (CGRect?) -> Void) {
        self.onStart = onStart
        self.onEnd = onEnd
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("no se usa desde un nib") }

    /// Si la app aún no está activa, el primer clic no se gasta en activarla:
    /// empieza el arrastre.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var dragging: CGRect? {
        guard let start, let current else { return nil }
        return CGRect(x: min(start.x, current.x), y: min(start.y, current.y),
                      width: abs(current.x - start.x), height: abs(current.y - start.y))
    }

    override func mouseDown(with event: NSEvent) {
        start = convert(event.locationInWindow, from: nil)
        current = start
        onStart()
    }

    override func mouseDragged(with event: NSEvent) {
        current = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        current = convert(event.locationInWindow, from: nil)
        let rect = dragging
        start = nil
        current = nil
        onEnd(rect)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        // Mientras se arrastra se ve el recuadro nuevo; si no, el elegido.
        guard let shown = dragging ?? region else { return }
        NSColor.clear.setFill()
        shown.fill(using: .copy)
        NSColor.white.setStroke()
        let border = NSBezierPath(rect: shown)
        border.lineWidth = 1
        border.stroke()
    }
}
