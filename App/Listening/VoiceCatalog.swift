import AVFoundation

/// Las voces de un idioma que Parla puede usar de verdad, para los selectores
/// de Ajustes y de la ventana de escucha.
///
/// Nunca filtra por el prefijo del identificador: dentro de Parla las voces de
/// Siri no aparecen (comprobado con `PARLA_PROBE_VOICES`), pero si algún día
/// aparecen y se pueden crear, se ofrecen.
enum VoiceCatalog {

    /// Las voces del sistema, con si este proceso las puede crear por su
    /// identificador. Crear cada una cuesta: llamarla una vez y guardar el resultado.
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
        !voices(for: language, among: installed()).isEmpty
    }
}
