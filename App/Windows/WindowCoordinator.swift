import AppKit
import SwiftUI

/// Las ventanas de Estudio, de la bienvenida y de escucha.
///
/// Son `NSWindow` con contenido SwiftUI y no escenas `Window`: el panel
/// flotante también tiene que poder abrir Estudio, y fuera de las escenas de
/// SwiftUI no hay `openWindow`.
@MainActor
final class WindowCoordinator: NSObject, NSWindowDelegate {
    let router = StudioRouter()

    private let preferences: Preferences
    private let studioContent: @MainActor (StudioRouter) -> AnyView
    private let welcomeContent: @MainActor () -> AnyView
    private let listeningContent: @MainActor () -> AnyView
    private let onListeningClose: @MainActor () -> Void
    private var studio: NSWindow?
    private var welcome: NSWindow?
    /// Una sola, reutilizada: abrirla con otro texto cambia el contenido.
    private(set) var listening: NSWindow?
    private var terminationObserver: (any NSObjectProtocol)?

    init(preferences: Preferences = .shared,
         studioContent: @escaping @MainActor (StudioRouter) -> AnyView,
         welcomeContent: @escaping @MainActor () -> AnyView,
         listeningContent: @escaping @MainActor () -> AnyView = { AnyView(EmptyView()) },
         onListeningClose: @escaping @MainActor () -> Void = {}) {
        self.preferences = preferences
        self.studioContent = studioContent
        self.welcomeContent = welcomeContent
        self.listeningContent = listeningContent
        self.onListeningClose = onListeningClose
        super.init()
        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.appWillTerminate() }
        }
    }

    func showStudio(_ section: StudioSection? = nil) {
        router.open(section)
        bringStudioToFront()
    }

    /// Estudio con una frase del historial a la vista y elegida.
    func showStudio(card id: UUID) {
        router.show(card: id)
        bringStudioToFront()
    }

    private func bringStudioToFront() {
        let window = studio ?? makeStudioWindow()
        studio = window
        bringToFront(window)
    }

    func showWelcome() {
        if let welcome, !welcome.isVisible {
            // Siempre desde el paso 1: una vista nueva no arrastra el paso de
            // la vez anterior.
            welcome.contentViewController = NSHostingController(rootView: welcomeContent())
        }
        let window = welcome ?? makeWelcomeWindow()
        welcome = window
        window.center()
        bringToFront(window)
    }

    /// La ventana «Escuchar». Normal, no flotante: recuerda su tamaño y posición.
    func showListening() {
        let window = listening ?? makeListeningWindow()
        listening = window
        bringToFront(window)
    }

    func closeWelcome() {
        welcome?.close()
    }

    /// Cerrarla en cualquier paso cuenta como vista: lo pendiente sigue en los
    /// avisos.
    func welcomeDidClose() {
        preferences.hasSeenWelcome = true
    }

    /// Salir con la bienvenida abierta también es cerrarla. «Reabrir Parla»
    /// termina la app sin cerrar la ventana, y sin esto la bienvenida volvía a
    /// empezar.
    func appWillTerminate() {
        if welcome?.isVisible == true { welcomeDidClose() }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === welcome { welcomeDidClose() }
        if window === listening { onListeningClose() }
    }

    /// Parla vive en la barra de menús y nunca es la app activa: sin activarla,
    /// la ventana se abre detrás de la app en uso. `activate()` a secas es
    /// cooperativa y macOS la ignora cuando quien la pide no es ya la activa.
    private func bringToFront(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeStudioWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: studioContent(router)))
        // El título no se ve, pero nombra la ventana en Mission Control y en el menú Ventana.
        window.title = "Estudio"
        // Sin barra de título a la vista: la barra de la marca de `StudioView` sube debajo, junto a los semáforos.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 760, height: 520)
        window.setContentSize(NSSize(width: 1100, height: 680))
        window.center()
        // Después de centrarla: si hay un marco guardado, gana.
        window.setFrameAutosaveName("Estudio")
        return window
    }

    private func makeListeningWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: listeningContent()))
        window.title = "Escuchar"
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 560, height: 420))
        window.center()
        // Después de centrarla: si hay un marco guardado, gana.
        window.setFrameAutosaveName("Escuchar")
        window.delegate = self
        return window
    }

    private func makeWelcomeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: welcomeContent()))
        window.title = "Bienvenida a Parla"
        window.styleMask.remove([.resizable, .miniaturizable])
        window.isReleasedWhenClosed = false
        window.delegate = self
        return window
    }
}
