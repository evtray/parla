import AVFoundation
import Synchronization

/// Las voces de un idioma que Parla puede usar de verdad, para los selectores
/// de Ajustes y de la ventana de escucha.
///
/// Nunca filtra por el prefijo del identificador: dentro de Parla las voces de
/// Siri no aparecen (comprobado con `PARLA_PROBE_VOICES`), pero si algún día
/// aparecen y se pueden crear, se ofrecen.
enum VoiceCatalog {

    /// `installed()`, guardado hasta que el sistema avisa de que cambiaron las
    /// voces (una descargada desde Ajustes del Sistema): crearlas todas tarda
    /// 50–150 ms, demasiado para cada botón.
    nonisolated static func current() -> [Speaker.VoiceOption] {
        if let cached = cache.voices.withLock({ $0 }) { return cached }
        let fresh = installed()
        cache.voices.withLock { $0 = fresh }
        return fresh
    }

    private static let cache = VoiceCache()

    /// Las voces del sistema, con si este proceso las puede crear por su
    /// identificador. Cuesta: mejor `current()`.
    nonisolated static func installed() -> [Speaker.VoiceOption] {
        AVSpeechSynthesisVoice.speechVoices().map {
            Speaker.VoiceOption(identifier: $0.identifier, language: $0.language,
                                quality: $0.quality.rawValue,
                                isNovelty: $0.voiceTraits.contains(.isNoveltyVoice),
                                name: $0.name,
                                isUsable: AVSpeechSynthesisVoice(identifier: $0.identifier) != nil)
        }
    }

    /// Las de `language` (código de dos letras) que se pueden usar, sin las de
    /// broma: premium y mejoradas primero, luego el acento preferido y luego el
    /// nombre.
    nonisolated static func voices(for language: String,
                                   among voices: [Speaker.VoiceOption]) -> [Speaker.VoiceOption] {
        voices
            .filter { $0.language.hasPrefix(language) && $0.isUsable && !$0.isNovelty }
            .sorted { a, b in
                if a.quality != b.quality { return a.quality > b.quality }
                let accentA = Speaker.prefersAccent(a, language: language)
                let accentB = Speaker.prefersAccent(b, language: language)
                if accentA != accentB { return accentA }
                if a.name != b.name { return a.name < b.name }
                return a.identifier < b.identifier
            }
    }

    /// La guardada si sigue instalada, se puede usar y es de ese idioma; si no,
    /// la automática.
    nonisolated static func resolve(savedID: String?, language: String,
                                    among voices: [Speaker.VoiceOption]) -> Speaker.VoiceOption? {
        if let savedID,
           let saved = Self.voices(for: language, among: voices).first(where: { $0.identifier == savedID }) {
            return saved
        }
        return Speaker.bestVoice(among: voices, language: language)
    }

    /// «Zoe (Premium) — Estados Unidos». El nombre del sistema ya dice si es
    /// premium o mejorada; las de Siri lo dicen aparte, porque se llaman «Voice 4».
    nonisolated static func label(for voice: Speaker.VoiceOption) -> String {
        var label = voice.name
        if voice.identifier.hasPrefix("com.apple.siri.") { label += " (Siri)" }
        let region = Locale(identifier: voice.language.replacingOccurrences(of: "_", with: "-"))
            .region?.identifier
        if let region, let country = Locale(identifier: "es").localizedString(forRegionCode: region) {
            label += " — \(country)"
        }
        return label
    }

    /// Si hay alguna voz de `language` que se pueda usar.
    nonisolated static func hasVoices(for language: String) -> Bool {
        !voices(for: language, among: current()).isEmpty
    }
}

/// La lista de voces guardada. Se olvida cuando el sistema avisa de un cambio.
private final class VoiceCache: Sendable {
    let voices = Mutex<[Speaker.VoiceOption]?>(nil)

    init() {
        // Sin cola: se olvida en el acto, antes de que nadie vuelva a pedirla.
        NotificationCenter.default.addObserver(
            forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification,
            object: nil, queue: nil
        ) { [unowned self] _ in
            voices.withLock { $0 = nil }
        }
    }
}
