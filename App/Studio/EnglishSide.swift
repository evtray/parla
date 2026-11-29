import ParlaCore

/// En qué lado de la tarjeta está el inglés: es lo que va en serif y lo que se
/// copia. No siempre es el mismo campo: depende del modo y del caso.
enum EnglishSide: Equatable {
    case source, result, both

    init(origin: String, kind: String?) {
        switch origin {
        case "system":
            self = .source
        case "screen":
            switch kind.flatMap(CaptureKind.init(rawValue:)) {
            case .translate: self = .result
            case .correct: self = .both
            default: self = .source    // entender, o una fila sin caso
            }
        default:
            self = .result             // voz: dices en español, sale en inglés
        }
    }

    var sourceIsEnglish: Bool { self != .result }
    var resultIsEnglish: Bool { self != .source }
}

extension StoredCard {
    var englishSide: EnglishSide { EnglishSide(origin: origin, kind: kind) }

    /// Lo que copia «Copiar el inglés». En una corrección, la versión corregida.
    var englishText: String { englishSide == .source ? source : result }

    /// El otro lado: el español, o el borrador en una corrección.
    var otherText: String { englishSide == .source ? result : source }

    /// Los textos sin el Markdown de una captura, para la fila del historial.
    /// Solo las capturas traen Markdown: el guion de diálogo de un subtítulo o
    /// un asterisco dicho en voz alta se quedan como están.
    var plainSource: String { origin == "screen" ? CardMarkdown.plainText(source) : source }
    var plainResult: String { origin == "screen" ? CardMarkdown.plainText(result) : result }
    var plainEnglishText: String { englishSide == .source ? plainSource : plainResult }
    var plainOtherText: String { englishSide == .source ? plainResult : plainSource }

    /// La búsqueda del historial: sobre el texto que se ve, no sobre los símbolos.
    func matches(search: String) -> Bool {
        plainSource.localizedStandardContains(search)
            || plainResult.localizedStandardContains(search)
    }
}

/// El icono y el nombre de cada origen en el historial. Sustituyen al emoji.
enum CardOriginStyle {
    static func symbol(origin: String) -> String {
        switch origin {
        case "screen": "crop"
        case "system": "captions.bubble"
        default: "mic"
        }
    }

    static func name(origin: String, kind: String?) -> String {
        switch origin {
        case "screen": kind.flatMap(CaptureKind.init(rawValue:))?.title ?? "Captura"
        case "system": "Subtítulos"
        default: "Voz"
        }
    }
}

extension CaptureCard {
    /// Lo que lee «Escuchar»: el mismo lado que copia el historial.
    var englishText: String {
        EnglishSide(origin: "screen", kind: kind.rawValue) == .source ? source : result
    }

    /// Lo que se manda a la voz: sin tuberías, almohadillas ni viñetas.
    var spokenText: String { CardMarkdown.plainText(englishText) }
}
