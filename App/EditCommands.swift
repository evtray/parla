import AppKit

/// Parla vive en la barra de menú y no enseña menú Edición, así que ⌘C, ⌘V,
/// ⌘X, ⌘A y ⌘Z podrían no llegar a la libreta ni a los campos de texto. Este
/// monitor los manda al campo activo antes que nada.
@MainActor
enum EditCommands {
    private static var monitor: Any?

    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let key = event.charactersIgnoringModifiers?.lowercased(),
                  let action = action(key: key, flags: event.modifierFlags),
                  NSApp.sendAction(action, to: nil, from: nil) else { return event }
            return nil
        }
    }

    /// La acción de edición de una tecla con ⌘ (o ⌘⇧), o `nil` si no es una.
    static func action(key: String, flags: NSEvent.ModifierFlags) -> Selector? {
        // Con Bloq Mayús, .capsLock viene en los modificadores: no cambia el atajo.
        let flags = flags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock)
        guard flags == .command || flags == [.command, .shift] else { return nil }
        let shift = flags.contains(.shift)
        return switch key {
        case "z": shift ? Selector(("redo:")) : Selector(("undo:"))
        case "x" where !shift: #selector(NSText.cut(_:))
        case "c" where !shift: #selector(NSText.copy(_:))
        case "v" where !shift: #selector(NSText.paste(_:))
        case "a" where !shift: #selector(NSText.selectAll(_:))
        default: nil
        }
    }
}
