import AppKit
import ApplicationServices
import ParlaCore

/// La selección de la app de delante por la API de Accesibilidad, y el ⌘C
/// para las que no la exponen. Todo error de AX es «sin texto» o «sin
/// contexto»: nunca un fallo que enseñar.
enum AccessibilitySelection {

    /// Lo que tarda como mucho una app en contestar. Sin tope, una app colgada
    /// deja el atajo esperando seis segundos.
    private static let messagingTimeout: Float = 0.5

    /// `kVK_ANSI_C`, sin importar Carbon por una constante.
    private static let keyC: CGKeyCode = 8

    static func read() async -> SelectedText? {
        guard let app = await frontmost() else { return nil }
        // Sobre Parla misma, la API no manda un mensaje a otro proceso: llama a
        // AppKit en este hilo, y tiene que ser el principal.
        if app.pid == getpid() { return await MainActor.run { selection(pid: app.pid, name: app.name) } }
        return selection(pid: app.pid, name: app.name)
    }

    private static func selection(pid: pid_t, name: String?) -> SelectedText? {
        // En el elemento del sistema vale para todos los de este proceso; en el
        // de la app no valdría para el elemento con el foco.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), messagingTimeout)
        let application = AXUIElementCreateApplication(pid)
        // Chromium (Orca, Claude, VS Code) solo expone su árbol si alguien lo
        // pide. Las demás apps ignoran el atributo.
        AXUIElementSetAttributeValue(application, "AXManualAccessibility" as CFString,
                                     kCFBooleanTrue)
        guard let focused = element(application, kAXFocusedUIElementAttribute) else { return nil }

        if let text = string(focused, kAXSelectedTextAttribute), !text.allSatisfy(\.isWhitespace) {
            return SelectedText(text: text, context: valueContext(focused),
                                appName: name, path: .accessibility)
        }
        // Las páginas web exponen la selección con marcadores de texto.
        if let marked = markedSelection(focused) {
            return SelectedText(text: marked.text, context: marked.context,
                                appName: name, path: .accessibility)
        }
        return nil
    }

    static func copy() async -> SelectedText? {
        // Una copia tardía de la consulta anterior se deshace antes de esta: si
        // no, se guardaría como si fuera lo que el usuario tenía copiado.
        await lateCopy?.value
        let name = await frontmost()?.name
        let outcome = await PasteboardCopy.copySelection(from: NSPasteboard.general) { sendCommandC() }
        switch outcome {
        case .copied(let text):
            return text.map { SelectedText(text: $0, context: nil, appName: name, path: .copy) }
        case .unreadable:
            Log.pipeline.error("selección: macOS no deja leer el portapapeles; no se copia")
            return nil
        case .noAnswer(let unanswered):
            let sent = ContinuousClock.now - PasteboardCopy.answerTimeout
            await MainActor.run {
                lateCopy = Task {
                    await PasteboardCopy.undoLateCopy(unanswered, in: NSPasteboard.general,
                                                      within: .milliseconds(1200)) { userActed(since: sent) }
                }
            }
            return nil
        }
    }

    @MainActor private static var lateCopy: Task<Void, Never>?

    // MARK: - Ayudantes

    private static func frontmost() async -> (pid: pid_t, name: String?)? {
        await MainActor.run {
            guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
            return (app.processIdentifier, app.localizedName)
        }
    }

    /// Una tecla o un clic del usuario desde `instant`. Los 0,1 s de margen son
    /// del propio ⌘C de Parla.
    private static func userActed(since instant: ContinuousClock.Instant) -> Bool {
        let elapsed = (ContinuousClock.now - instant) / .seconds(1) - 0.1
        return [CGEventType.keyDown, .leftMouseDown, .rightMouseDown].contains {
            CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) < elapsed
        }
    }

    /// De una fuente privada: así el ⌃⌥ que el usuario aún tenga pulsado del
    /// atajo no se suma al ⌘C.
    private static func sendCommandC() {
        let source = CGEventSource(stateID: .privateState)
        for keyDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: keyC, keyDown: keyDown)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }

    /// Campos de texto y vistas nativas: el texto entero y el rango elegido.
    private static func valueContext(_ element: AXUIElement) -> String? {
        guard let value = string(element, kAXValueAttribute),
              let selected = range(element, kAXSelectedTextRangeAttribute), selected.length > 0,
              let range = Range(NSRange(location: selected.location, length: selected.length),
                                in: value)
        else { return nil }
        return SentenceContext.sentence(in: value, around: range)
    }

    /// Safari, Chrome y las apps Electron: la selección es un rango de
    /// marcadores; su párrafo da la oración.
    private static func markedSelection(_ element: AXUIElement) -> (text: String, context: String?)? {
        guard let selection = attribute(element, "AXSelectedTextMarkerRange"),
              let text = parameterized(element, "AXStringForTextMarkerRange", selection) as? String,
              !text.allSatisfy(\.isWhitespace)
        else { return nil }
        guard let start = parameterized(element, "AXStartTextMarkerForTextMarkerRange", selection),
              let paragraph = parameterized(element, "AXParagraphTextMarkerRangeForTextMarker", start),
              let paragraphText = parameterized(element, "AXStringForTextMarkerRange",
                                                paragraph) as? String
        else { return (text, nil) }
        return (text, SentenceContext.sentence(in: paragraphText, selection: text,
                                               offset: offset(of: start, in: paragraph, element)))
    }

    /// Cuántas letras hay entre el principio del párrafo y la selección: dice
    /// cuál es, si la palabra sale dos veces.
    private static func offset(of start: CFTypeRef, in paragraph: CFTypeRef, _ element: AXUIElement) -> Int? {
        guard let first = parameterized(element, "AXStartTextMarkerForTextMarkerRange", paragraph),
              let before = parameterized(element, "AXTextMarkerRangeForUnorderedTextMarkers",
                                         [first, start] as CFArray)
        else { return nil }
        return (parameterized(element, "AXStringForTextMarkerRange", before) as? String)?.count
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success
        else { return nil }
        return value
    }

    private static func parameterized(_ element: AXUIElement, _ name: String,
                                      _ parameter: CFTypeRef) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, name as CFString, parameter,
                                                         &value) == .success
        else { return nil }
        return value
    }

    private static func element(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = attribute(element, name),
              CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }

    private static func string(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }

    private static func range(_ element: AXUIElement, _ name: String) -> CFRange? {
        guard let value = attribute(element, name), CFGetTypeID(value) == AXValueGetTypeID()
        else { return nil }
        var range = CFRange()
        guard AXValueGetValue(value as! AXValue, .cfRange, &range) else { return nil }
        return range
    }
}
