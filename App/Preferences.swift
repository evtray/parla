import Foundation
import ParlaCore

/// Lo que se elige en Ajustes y sobrevive a cerrar la app.
///
/// `UserDefaults` es seguro entre hilos aunque el SDK no lo declare `Sendable`.
struct Preferences: @unchecked Sendable {
    static let shared = Preferences(defaults: .standard)

    /// Inyectable para que los tests escriban en un almacén propio y no en los
    /// ajustes reales.
    let defaults: UserDefaults

    /// Público para que la tarjeta lo lea con `@AppStorage` y cambie a la vez
    /// en todas las capturas del panel.
    static let captureLayoutKey = "captureLayout"

    private enum Key {
        static let translationMode = "translationMode"
        static let model = "model"
        static let liveModel = "liveModel"
        static let liveSetupMemory = "liveSetupMemory"
        static let liveRhythm = "liveRhythm"
        static let liveDisplay = "liveDisplay"
        static let inputDeviceUID = "inputDeviceUID"
        static let readsSubtitlesAloud = "readsSubtitlesAloud"
        static let hasSeenWelcome = "hasSeenWelcome"
        static let screenRecordingRequested = "screenRecordingRequested"
        static let voiceIDs = "voiceIDs"
        static let listeningSpeed = "listeningSpeed"
        static let libretaInformal = "libretaInformal"
        static let libretaModel = "libretaModel"
        static let reviewDismissedAt = "reviewDismissedAt"
    }

    var translationMode: TranslationMode {
        get {
            defaults.string(forKey: Key.translationMode)
                .flatMap(TranslationMode.init(rawValue:)) ?? .immediate
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.translationMode) }
    }

    /// Un identificador guardado que ya no existe cae al modelo por defecto:
    /// la app nunca se queda sin modelo con el que traducir.
    var model: ClaudeModel {
        get {
            defaults.string(forKey: Key.model)
                .flatMap(ClaudeModel.init(rawValue:)) ?? .default
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.model) }
    }

    /// La lectura en vivo traduce muchas líneas cortas: por defecto, el modelo
    /// más barato, aparte del de las capturas y la voz.
    var liveModel: ClaudeModel {
        get {
            defaults.string(forKey: Key.liveModel)
                .flatMap(ClaudeModel.init(rawValue:)) ?? .haiku55
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.liveModel) }
    }

    /// Lo último que se configuró en la lectura en vivo, en JSON. Uno ilegible
    /// (de otra versión) se olvida: la próxima vez se pregunta de nuevo.
    var liveSetupMemory: LiveSetupMemory {
        get {
            defaults.data(forKey: Key.liveSetupMemory)
                .flatMap { try? JSONDecoder().decode(LiveSetupMemory.self, from: $0) }
                ?? LiveSetupMemory()
        }
        nonmutating set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: Key.liveSetupMemory)
        }
    }

    var liveRhythm: LiveRhythm {
        get {
            defaults.string(forKey: Key.liveRhythm)
                .flatMap(LiveRhythm.init(rawValue:)) ?? .automatic
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.liveRhythm) }
    }

    /// El panel (B) es lo que menos estorba la primera vez.
    var liveDisplay: LiveDisplay {
        get {
            defaults.string(forKey: Key.liveDisplay)
                .flatMap(LiveDisplay.init(rawValue:)) ?? .panel
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.liveDisplay) }
    }

    /// `nil` es "el micrófono del sistema".
    var inputDeviceUID: String? {
        get { defaults.string(forKey: Key.inputDeviceUID) }
        nonmutating set {
            if let newValue {
                defaults.set(newValue, forKey: Key.inputDeviceUID)
            } else {
                defaults.removeObject(forKey: Key.inputDeviceUID)
            }
        }
    }

    /// Leer en voz alta las frases traducidas de los subtítulos. Encendido si
    /// nunca se tocó.
    var readsSubtitlesAloud: Bool {
        get { defaults.object(forKey: Key.readsSubtitlesAloud) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Key.readsSubtitlesAloud) }
    }

    /// La bienvenida sale sola solo la primera vez. Cerrarla en cualquier paso
    /// cuenta como vista.
    var hasSeenWelcome: Bool {
        get { defaults.bool(forKey: Key.hasSeenWelcome) }
        nonmutating set { defaults.set(newValue, forKey: Key.hasSeenWelcome) }
    }

    /// macOS enseña el diálogo de Grabación de pantalla una sola vez por app.
    /// Recordarlo entre arranques decide si se ofrece «Permitir» o Ajustes del
    /// Sistema.
    var screenRecordingRequested: Bool {
        get { defaults.bool(forKey: Key.screenRecordingRequested) }
        nonmutating set { defaults.set(newValue, forKey: Key.screenRecordingRequested) }
    }

    /// La voz elegida para cada idioma (código de dos letras). Sin entrada es
    /// «Automática».
    var voiceIDs: [String: String] {
        get { defaults.dictionary(forKey: Key.voiceIDs) as? [String: String] ?? [:] }
        nonmutating set { defaults.set(newValue, forKey: Key.voiceIDs) }
    }

    /// Bloques si nunca se eligió o si lo guardado ya no es un modo.
    var captureLayout: CaptureLayout {
        get {
            defaults.string(forKey: Self.captureLayoutKey)
                .flatMap(CaptureLayout.init(rawValue:)) ?? .blocks
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.captureLayoutKey) }
    }

    /// La velocidad de la ventana de escucha. Una guardada que ya no es un
    /// paso cae a 1×.
    var listeningSpeed: ListeningSpeed {
        get {
            (defaults.object(forKey: Key.listeningSpeed) as? Double)
                .flatMap(ListeningSpeed.init(rawValue:)) ?? .x100
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.listeningSpeed) }
    }

    /// Lo informal que la libreta no marca (voseo, «porfa»…). Sin guardar,
    /// la lista de partida de Tilde.
    var libretaInformal: [String] {
        get { defaults.stringArray(forKey: Key.libretaInformal) ?? InformalSeed.words }
        nonmutating set { defaults.set(newValue, forKey: Key.libretaInformal) }
    }

    /// El modelo de la libreta, aparte del de traducir: Haiku no encuentra
    /// ni las faltas más claras. Por defecto, Opus 5.5.
    var libretaModel: ClaudeModel {
        get {
            defaults.string(forKey: Key.libretaModel)
                .flatMap(ClaudeModel.init(rawValue:)) ?? .opus55
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.libretaModel) }
    }

    /// Cuándo se quitó del panel el repaso del día: ese día no vuelve a salir solo.
    var reviewDismissedAt: Date? {
        get { defaults.object(forKey: Key.reviewDismissedAt) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Key.reviewDismissedAt) }
    }
}
