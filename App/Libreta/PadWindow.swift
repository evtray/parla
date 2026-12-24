import AppKit
import SwiftUI
import ParlaCore

/// La ventana de la libreta: flotante, cuelga del icono de la barra y no se
/// esconde al cambiar de app. Cerrarla (✕, Esc, la casilla o el atajo) solo la
/// esconde: la nota sigue ahí al volver.
@MainActor
final class PadWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var escMonitor: Any?
    private let model: PadModel
    private let openSettings: () -> Void
    private let openHistory: () -> Void
    /// Avisa al abrir (`true`) y al esconder (`false`), venga de donde venga.
    private let onVisibilityChange: (Bool) -> Void

    init(model: PadModel, openSettings: @escaping () -> Void, openHistory: @escaping () -> Void,
         onVisibilityChange: @escaping (Bool) -> Void) {
        self.model = model
        self.openSettings = openSettings
        self.openHistory = openHistory
        self.onVisibilityChange = onVisibilityChange
        super.init()
        // ⌘H esconde la app con la libreta dentro; al volver, vuelve si estaba.
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(appDidHide),
                           name: NSApplication.didHideNotification, object: nil)
        center.addObserver(self, selector: #selector(appDidUnhide),
                           name: NSApplication.didUnhideNotification, object: nil)
    }

    @objc private func appDidHide() { onVisibilityChange(false) }
    @objc private func appDidUnhide() { onVisibilityChange(isVisible) }

    /// Sin minimizar: minimizada no se ve, pero la casilla seguiría «Abierta».
    static let styleMask: NSWindow.StyleMask = [.titled, .closable, .resizable]

    var isVisible: Bool { window?.isVisible == true }

    /// Abierta: la cierra. Cerrada: la abre bajo el icono.
    func toggle(anchor: (icon: NSRect, screen: NSRect)?) {
        if isVisible { hide() } else { show(anchor: anchor) }
    }

    /// La abre o la trae delante, con el cursor listo. Con `anchor` se coloca
    /// bajo el icono; sin él, donde estuvo la última vez.
    func show(anchor: (icon: NSRect, screen: NSRect)?) {
        let w = window ?? makeWindow()
        if let anchor {
            let frame = PadPlacement.frame(size: w.frame.size, below: anchor.icon, in: anchor.screen)
            w.setFrame(frame, display: false)
        }
        NSApplication.shared.activate()
        w.makeKeyAndOrderFront(nil)
        onVisibilityChange(true)
        model.editor?.focus()
        // La primera vez la vista aún no está puesta: se enfoca en la siguiente vuelta.
        DispatchQueue.main.async { [model] in model.editor?.focus() }
    }

    func hide() {
        guard let window, window.isVisible else { return }
        window.orderOut(nil)
        onVisibilityChange(false)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hide()
        return false
    }

    /// Esc cierra la libreta solo si es Esc a secas, en su ventana, sin un
    /// diálogo encima y sin una tilde a medias (ahí Esc cancela la tecla muerta).
    static func shouldCloseOnEscape(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, isPadWindow: Bool,
                                    hasSheet: Bool, hasMarkedText: Bool) -> Bool {
        keyCode == 53 && modifiers.intersection(.deviceIndependentFlagsMask).isEmpty
            && isPadWindow && !hasSheet && !hasMarkedText
    }

    private func makeWindow() -> NSWindow {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 420),
                         styleMask: Self.styleMask, backing: .buffered, defer: false)
        w.title = "Libreta"
        w.isReleasedWhenClosed = false
        w.level = .floating
        w.hidesOnDeactivate = false
        w.delegate = self
        w.contentView = NSHostingView(rootView: PadView(model: model, openSettings: openSettings,
                                                        openHistory: openHistory))
        if !w.setFrameUsingName("Libreta") { w.center() }
        w.setFrameAutosaveName("Libreta")
        window = w
        installEscape()
        return w
    }

    private func installEscape() {
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let window = self.window,
                  Self.shouldCloseOnEscape(
                      keyCode: event.keyCode, modifiers: event.modifierFlags,
                      isPadWindow: event.window === window, hasSheet: window.attachedSheet != nil,
                      hasMarkedText: (window.firstResponder as? NSTextView)?.hasMarkedText() == true)
            else { return event }
            self.hide()
            return nil
        }
    }
}
