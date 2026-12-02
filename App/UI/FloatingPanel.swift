import AppKit
import Observation
import SwiftUI

/// Ventana que flota sobre cualquier app y no roba el foco.
final class FloatingPanel: NSPanel {

    /// Lo que la cabecera de SwiftUI necesita de la ventana: saber si está
    /// ampliada y pedir que cambie.
    let handle = FloatingPanelHandle()

    /// El marco de antes de ampliar, para volver a él.
    private var collapsedFrame: NSRect?

    /// El panel de la lectura en vivo recuerda su sitio aparte del de las
    /// capturas: pueden estar abiertos a la vez.
    init<Content: View>(autosaveName: String = "ParlaFloatingPanel",
                        @ViewBuilder view: () -> Content) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 300),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView, .resizable],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        // Sigue al usuario entre escritorios y aparece sobre apps a pantalla completa.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        // Transparente para que mande la forma redondeada del contenido; el
        // fondo lo pinta `PanelChrome`, de borde a borde, sin huecos que dejen
        // pasar el clic a la ventana de detrás.
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        // Por debajo, la cabecera y una tarjeta ya no caben.
        minSize = NSSize(width: 320, height: 180)
        for button: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
        handle.panel = self
        contentView = NSHostingView(rootView: view().environment(handle))

        let hadSavedFrame = UserDefaults.standard
            .string(forKey: "NSWindow Frame \(autosaveName)") != nil
        setFrameAutosaveName(autosaveName)
        if !hadSavedFrame { positionBottomRight() }
    }

    /// Nunca es la ventana con foco: el usuario sigue escribiendo en su editor.
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Alterna entre el tamaño que el usuario le dio y casi todo el alto de la
    /// pantalla, para leer el historial sin arrastrar el borde.
    func toggleExpanded() {
        if let collapsedFrame {
            self.collapsedFrame = nil
            setFrame(collapsedFrame, display: true, animate: true)
        } else if let visible = (screen ?? NSScreen.main)?.visibleFrame {
            collapsedFrame = frame
            setFrame(Self.expandedFrame(from: frame, in: visible), display: true, animate: true)
        }
        handle.isExpanded = collapsedFrame != nil
    }

    /// Ampliado: todo el alto útil y al menos 560 de ancho. Se queda pegado al
    /// lado de la pantalla en el que estaba, para no saltar al otro extremo.
    static func expandedFrame(from frame: NSRect, in visible: NSRect,
                              margin: CGFloat = 24) -> NSRect {
        let width = min(max(frame.width, 560), visible.width - 2 * margin)
        let height = visible.height - 2 * margin
        let x = frame.midX >= visible.midX
            ? min(frame.maxX, visible.maxX - margin) - width
            : max(frame.minX, visible.minX + margin)
        let clampedX = min(max(x, visible.minX + margin), visible.maxX - margin - width)
        return NSRect(x: clampedX, y: visible.minY + margin, width: width, height: height)
    }

    private func positionBottomRight() {
        guard let visible = NSScreen.main?.visibleFrame else { return }
        setFrameOrigin(NSPoint(x: visible.maxX - frame.width - 24,
                               y: visible.minY + 24))
    }
}

/// El puente entre la ventana y su contenido SwiftUI, que va en el entorno.
@MainActor @Observable
final class FloatingPanelHandle {
    fileprivate(set) var isExpanded = false
    @ObservationIgnored fileprivate weak var panel: FloatingPanel?

    func toggleExpanded() { panel?.toggleExpanded() }
}
