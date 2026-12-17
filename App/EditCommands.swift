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
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            guard flags == .command || flags == [.command, .shift],
                  let key = event.charactersIgnoringModifiers?.lowercased() else { return event }
            let shift = flags.contains(.shift)
            let action: Selector? = switch key {
            case "z": shift ? Selector(("redo:")) : Selector(("undo:"))
            case "x" where !shift: #selector(NSText.cut(_:))
            case "c" where !shift: #selector(NSText.copy(_:))
            case "v" where !shift: #selector(NSText.paste(_:))
            case "a" where !shift: #selector(NSText.selectAll(_:))
            default: nil
            }
            guard let action, NSApp.sendAction(action, to: nil, from: nil) else { return event }
            return nil
        }
    }
}
