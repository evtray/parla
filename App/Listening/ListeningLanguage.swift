/// En qué idioma se lee una tarjeta en la ventana «Escuchar».
///
/// El lado en inglés es inglés por definición: detectarlo se equivoca con
/// textos cortos («Bravo!» sale portugués, «Taxi!» rumano). Solo el original de
/// una captura de «entender» puede venir en otro idioma.
enum ListeningLanguage {
    nonisolated static func language(origin: String, kind: String?, text: String,
                                     hasVoices: (String) -> Bool) -> String {
        guard origin == "screen", kind == "understand" else { return "en" }
        // «zh-Hans» → «zh»: las voces se buscan por el código de dos letras.
        let detected = String(Speaker.language(of: text).prefix { $0 != "-" })
        return hasVoices(detected) ? detected : "en"
    }
}
