import AppKit

/// Un tipo de un ítem del portapapeles con sus bytes. En lista y no en
/// diccionario: el orden de los tipos es la preferencia de la app que copió, y
/// la que pega elige por él (texto con formato antes que texto plano).
struct PasteboardEntry: Equatable, Sendable {
    let type: String
    let data: Data
}

/// Lo que `PasteboardCopy` necesita del portapapeles, para probarlo sin tocar
/// el de verdad.
protocol PasteboardAccess: AnyObject {
    var changeCount: Int { get }
    func snapshot() -> [[PasteboardEntry]]
    func restore(_ items: [[PasteboardEntry]])
    func string() -> String?
}

/// Copia lo seleccionado en la app de delante sin que el usuario pierda lo que
/// tenía copiado: foto del portapapeles, ⌘C, leer y devolver la foto.
enum PasteboardCopy {
    static func copySelection(from pasteboard: any PasteboardAccess,
                              sendCopy: () -> Void,
                              timeout: Duration = .milliseconds(350)) async -> String? {
        let saved = pasteboard.snapshot()
        let before = pasteboard.changeCount
        sendCopy()

        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        // `clearContents` sube el contador antes de que llegue el texto: se
        // espera a que haya texto, no solo a que algo cambie.
        while clock.now < deadline,
              pasteboard.changeCount == before || pasteboard.string() == nil {
            try? await Task.sleep(for: .milliseconds(20))
        }
        // Si la app no copió nada, el portapapeles sigue intacto: no se toca.
        guard pasteboard.changeCount != before else { return nil }
        let text = pasteboard.string()
        pasteboard.restore(saved)
        return text
    }
}

extension NSPasteboard: PasteboardAccess {
    func snapshot() -> [[PasteboardEntry]] {
        (pasteboardItems ?? []).map { item in
            item.types.compactMap { type in
                item.data(forType: type).map { PasteboardEntry(type: type.rawValue, data: $0) }
            }
        }
    }

    func restore(_ items: [[PasteboardEntry]]) {
        clearContents()
        guard !items.isEmpty else { return }
        writeObjects(items.map { entries in
            let item = NSPasteboardItem()
            for entry in entries {
                item.setData(entry.data, forType: NSPasteboard.PasteboardType(entry.type))
            }
            return item
        })
    }

    func string() -> String? {
        string(forType: .string)
    }
}
