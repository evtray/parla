import ApplicationServices
import Foundation

/// Por dónde llegó lo seleccionado: lo dice la sonda y el log.
enum SelectionPath: String, Sendable {
    case accessibility
    case copy
}

/// Lo seleccionado en la app de delante y, si se pudo, la oración de
/// alrededor, que es lo que deja elegir la acepción.
struct SelectedText: Equatable, Sendable {
    var text: String
    var context: String?
    var appName: String?
    var path: SelectionPath
    /// La oración salió de leer la pantalla, no de la app.
    var contextFromScreen = false
}

enum SelectionOutcome: Equatable, Sendable {
    case text(SelectedText)
    case nothing
    case noPermission
}

/// Lee la selección de cualquier app: primero por Accesibilidad, que da
/// también el contexto en las apps que lo exponen; si no, copiándola. Sin
/// contexto, lo busca en la pantalla.
struct SelectionReader: Sendable {
    let isTrusted: @Sendable () -> Bool
    let askForTrust: @Sendable () -> Void
    let accessibility: @Sendable () async -> SelectedText?
    let copy: @Sendable () async -> SelectedText?
    let screenContext: @Sendable (String) async -> String?

    func read() async -> SelectionOutcome {
        guard isTrusted() else {
            askForTrust()
            return .noPermission
        }
        var found = await accessibility()
        if found.map({ Self.isBlank($0.text) }) ?? true {
            found = await copy()
        }
        guard var selected = found, !Self.isBlank(selected.text) else { return .nothing }
        if selected.context == nil {
            selected.context = await screenContext(selected.text)
            selected.contextFromScreen = selected.context != nil
        }
        return .text(selected)
    }

    private static func isBlank(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }

    static let live = SelectionReader(
        isTrusted: { AXIsProcessTrusted() },
        askForTrust: {
            // El literal y no `kAXTrustedCheckOptionPrompt`: esa constante es un
            // `var` global que Swift 6 no deja leer desde aquí.
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        },
        accessibility: { await AccessibilitySelection.read() },
        copy: { await AccessibilitySelection.copy() },
        screenContext: { await ScreenContextReader.context(for: $0) })
}
