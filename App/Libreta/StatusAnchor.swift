import AppKit

/// Dónde está el icono de Parla en la barra de menú. `MenuBarExtra` no lo
/// expone: se busca la ventana del ítem de estado entre las de la app.
enum StatusAnchor {
    /// El marco del icono y la zona útil de su pantalla, o `nil` si no está o
    /// no se ve (p. ej. escondido tras la muesca).
    @MainActor static func current() -> (icon: NSRect, screen: NSRect)? {
        guard let window = NSApp.windows.first(where: { String(describing: type(of: $0)).contains("StatusBarWindow") }),
              window.occlusionState.contains(.visible),
              let screen = window.screen else { return nil }
        return (window.frame, screen.visibleFrame)
    }
}
