import Foundation
import Observation
import ParlaCore

/// De dónde salió la tarjeta. Las tres clases comparten el panel y el orden.
enum CardOrigin: Sendable {
    case voice(Utterance)
    case capture(Capture)
    case lookup(LookupQuery)
}

enum CardState: Sendable {
    case pending
    case ready(Card)
    case readyCapture(CaptureCard)
    case readyLookup(LookupCard)
    case failed(ExplainerError)
}

@MainActor
@Observable
final class CardPresentation: Identifiable {
    let origin: CardOrigin
    var state: CardState
    /// El caso que el usuario pidió con «¿No era eso?». `nil`: decide el modelo.
    var forcedKind: CaptureKind? = nil
    /// Una captura o una consulta plegada es una sola línea en el panel: así se
    /// vuelve a una anterior sin recorrer textos largos. La nueva llega abierta.
    var isExpanded = true
    /// Lo guardado desde esta tarjeta: `nil` es la glosa principal; un número,
    /// esa acepción de `meanings`.
    var savedMeanings: Set<Int?> = []

    nonisolated var id: UUID {
        switch origin {
        case .voice(let utterance): utterance.id
        case .capture(let capture): capture.id
        case .lookup(let query): query.id
        }
    }

    /// Cuándo se dijo la frase, se tomó la captura o se hizo la consulta. Ordena el panel, porque
    /// las respuestas llegan desordenadas.
    nonisolated var date: Date {
        switch origin {
        case .voice(let utterance): utterance.startedAt
        case .capture(let capture): capture.capturedAt
        case .lookup(let query): query.askedAt
        }
    }

    var utterance: Utterance? {
        if case .voice(let utterance) = origin { return utterance }
        return nil
    }

    var capture: Capture? {
        if case .capture(let capture) = origin { return capture }
        return nil
    }

    var lookup: LookupQuery? {
        if case .lookup(let query) = origin { return query }
        return nil
    }

    /// Las capturas y las consultas se pliegan; las frases de la voz, no.
    var folds: Bool { utterance == nil }

    init(utterance: Utterance, state: CardState = .pending) {
        self.origin = .voice(utterance)
        self.state = state
    }

    init(capture: Capture, state: CardState = .pending) {
        self.origin = .capture(capture)
        self.state = state
    }

    init(lookup: LookupQuery, state: CardState = .pending) {
        self.origin = .lookup(lookup)
        self.state = state
    }
}

extension CardPresentation {
    /// Lo que se lee en la línea de una tarjeta plegada: el original de la
    /// captura, sin Markdown y sin saltos de línea, o la unidad de la consulta
    /// con su glosa; si no, qué pasó con ella.
    var foldedPreview: String {
        switch state {
        case .pending, .ready:
            lookup.map { Self.oneLine($0.selection) } ?? ""
        case .readyCapture(let card) where card.kind == .skip:
            "No encontré texto en la captura."
        case .readyCapture(let card):
            CardMarkdown.plainText(card.source)
                .split(whereSeparator: \.isNewline)
                .joined(separator: " ")
        case .readyLookup(let card) where card.kind == .skip:
            Self.nothingToExplain
        case .readyLookup(let card):
            [Self.oneLine(card.unit), Self.gloss(card)].filter { !$0.isEmpty }.joined(separator: " — ")
        case .failed(let error):
            error == .refused && capture != nil
                ? "No se pudo leer esta captura." : error.readableMessage
        }
    }

    static let nothingToExplain = "No hay nada que explicar aquí."

    /// La glosa; en una oración, su traducción; sin contexto, las acepciones.
    private static func gloss(_ card: LookupCard) -> String {
        if card.kind == .sentence { return oneLine(card.sentenceTranslation) }
        return card.meaning.isEmpty ? card.meanings.joined(separator: " · ") : card.meaning
    }

    private static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

extension ExplainerError {
    /// Mensaje para el usuario. El rate limit no es un fallo de red y no debe
    /// invitar a reintentar de inmediato.
    var readableMessage: String {
        switch self {
        case .missingAPIKey: "Falta tu clave de la API. Ábrela en Ajustes."
        case .rateLimited:   "Vas muy rápido para la API. Espera unos segundos."
        case .server(let s, let m):
            m.map { "Error \(s): \($0)" } ?? "El servidor respondió \(s). Puedes reintentar."
        case .refused:       "No se pudo traducir esta frase."
        case .malformedResponse: "La respuesta llegó incompleta. Puedes reintentar."
        case .network(let m): "Sin conexión: \(m)"
        }
    }

    var allowsRetry: Bool {
        switch self {
        case .rateLimited, .missingAPIKey, .refused: false
        case .server, .malformedResponse, .network: true
        }
    }
}
