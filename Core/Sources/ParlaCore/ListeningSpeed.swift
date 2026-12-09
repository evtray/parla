/// Los pasos de velocidad de la ventana de escucha.
///
/// La escala de `AVSpeechUtterance.rate` no es lineal: medida con Zoe y Ava
/// (Premium), 0 → 0,56×, 0,2 → 0,73×, 0,5 → 1×, 0,55 → 1,29×, 0,58 → 1,48×,
/// 0,65 → 1,88× y 0,7 → 2,19×. Ni con 0 se llega a 0,5×: el paso más lento
/// suena a ~0,56×. `ListeningSpeedCalibrationTests` lo comprueba con una voz real.
public enum ListeningSpeed: Double, CaseIterable, Sendable, Identifiable {
    case x050 = 0.5, x075 = 0.75, x100 = 1, x125 = 1.25, x150 = 1.5, x200 = 2

    public var id: Double { rawValue }

    public var label: String {
        switch self {
        case .x050: "0.5×"
        case .x075: "0.75×"
        case .x100: "1×"
        case .x125: "1.25×"
        case .x150: "1.5×"
        case .x200: "2×"
        }
    }

    /// Para `AVSpeechUtterance.rate`. 0,5 es `AVSpeechUtteranceDefaultSpeechRate`.
    public var utteranceRate: Float {
        switch self {
        case .x050: 0.0
        case .x075: 0.22
        case .x100: 0.5
        case .x125: 0.54
        case .x150: 0.585
        case .x200: 0.67
        }
    }
}
