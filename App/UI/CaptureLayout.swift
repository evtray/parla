/// Cómo enseña la tarjeta de una captura el original y su resultado.
enum CaptureLayout: String, CaseIterable {
    /// El original entero y, debajo, el resultado entero.
    case blocks
    /// Cada oración del original con su traducción debajo.
    case interlinear

    var title: String {
        switch self {
        case .blocks: "Bloques"
        case .interlinear: "Intercalado"
        }
    }

    /// El selector va en la cabecera de la tarjeta: con texto no cabe a 320 pt.
    var systemImage: String {
        switch self {
        case .blocks: "square.split.1x2"
        case .interlinear: "text.alignleft"
        }
    }
}
