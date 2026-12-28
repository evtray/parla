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
    /// Hay algo copiado, se pueda leer o no.
    var hasContent: Bool { get }
    func snapshot() -> [[PasteboardEntry]]
    func restore(_ items: [[PasteboardEntry]])
    func string() -> String?
}

/// Copia lo seleccionado en la app de delante sin que el usuario pierda lo que
/// tenía copiado: foto del portapapeles, ⌘C, leer y devolver la foto.
enum PasteboardCopy {
    enum Outcome: Equatable {
        /// `nil`: la app copió algo que no es texto.
        case copied(String?)
        /// La app no contestó a tiempo; aún puede hacerlo: `undoLateCopy`.
        case noAnswer(Unanswered)
        /// macOS no deja leer lo que hay copiado: no se podría devolver.
        case unreadable
    }

    struct Unanswered: Equatable, Sendable {
        let saved: [[PasteboardEntry]]
        let changeCount: Int
    }

    /// Da tiempo a una app Electron recién despertada, que contesta más tarde la
    /// primera vez.
    static let answerTimeout = Duration.milliseconds(800)

    static func copySelection(from pasteboard: any PasteboardAccess,
                              sendCopy: () -> Void,
                              timeout: Duration = answerTimeout) async -> Outcome {
        let saved = pasteboard.snapshot()
        guard !pasteboard.hasContent || saved.contains(where: { !$0.isEmpty }) else { return .unreadable }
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
        guard pasteboard.changeCount != before else {
            return .noAnswer(Unanswered(saved: saved, changeCount: before))
        }
        let text = pasteboard.string()
        pasteboard.restore(saved)
        return .copied(text)
    }

    /// Si la app copia cuando ya nadie la espera, devuelve lo que había. No toca
    /// nada si el usuario hizo algo entretanto (`userActed`): esa copia puede
    /// ser suya.
    static func undoLateCopy(_ unanswered: Unanswered, in pasteboard: any PasteboardAccess,
                             within window: Duration, userActed: @Sendable () -> Bool) async {
        let clock = ContinuousClock()
        let deadline = clock.now + window
        while clock.now < deadline, pasteboard.changeCount == unanswered.changeCount {
            try? await Task.sleep(for: .milliseconds(20))
        }
        guard pasteboard.changeCount != unanswered.changeCount, !userActed() else { return }
        // La app vacía y escribe en dos pasos: que termine antes de devolverlo.
        try? await Task.sleep(for: .milliseconds(50))
        pasteboard.restore(unanswered.saved)
    }
}

extension NSPasteboard: PasteboardAccess {
    var hasContent: Bool { !(types ?? []).isEmpty }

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
