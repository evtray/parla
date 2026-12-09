import AVFoundation
import Testing
@testable import Parla

private func option(_ id: String, _ language: String, _ quality: Int, name: String = "",
                    novelty: Bool = false, usable: Bool = true) -> Speaker.VoiceOption {
    Speaker.VoiceOption(identifier: id, language: language, quality: quality,
                        isNovelty: novelty, name: name, isUsable: usable)
}
private let ava = option("com.apple.voice.premium.en-US.Ava", "en-US", 3, name: "Ava (Premium)")
private let zoe = option("com.apple.voice.premium.en-US.Zoe", "en-US", 3, name: "Zoe (Premium)")
private let daniel = option("com.apple.voice.enhanced.en-GB.Daniel", "en-GB", 2, name: "Daniel (Enhanced)")
private let samantha = option("com.apple.voice.compact.en-US.Samantha", "en-US", 1, name: "Samantha")
private let karen = option("com.apple.voice.compact.en-AU.Karen", "en-AU", 1, name: "Karen")
private let nora = option("com.apple.siri.natural.Nora", "en-US", 2, name: "Voice 4", usable: false)
private let bells = option("com.apple.speech.synthesis.voice.Bells", "en-US", 1, name: "Bells", novelty: true)

@Test func elCatalogoQuitaLasDeBromaYLasQueNoSePuedenCrear() {
    let ids = VoiceCatalog.voices(for: "en", among: [samantha, nora, bells]).map(\.identifier)
    #expect(ids == [samantha.identifier])
}
@Test func elCatalogoOrdenaPorCalidadLuegoAcentoLuegoNombre() {
    let ids = VoiceCatalog.voices(for: "en", among: [samantha, karen, daniel, zoe, ava]).map(\.identifier)
    #expect(ids == [ava, zoe, daniel, samantha, karen].map(\.identifier))
}
@Test func laVozGuardadaGanaALaAutomatica() {
    #expect(VoiceCatalog.resolve(savedID: zoe.identifier, language: "en", among: [ava, zoe])?.identifier
            == zoe.identifier)
}
@Test func unaVozGuardadaQueYaNoEstaCaeALaAutomatica() {
    #expect(VoiceCatalog.resolve(savedID: "com.apple.voice.premium.en-US.Borrada", language: "en",
                                 among: [ava, zoe])?.identifier == ava.identifier)
}
@Test func unaVozGuardadaQueNoSePuedeCrearCaeALaAutomatica() {
    #expect(VoiceCatalog.resolve(savedID: nora.identifier, language: "en", among: [nora, samantha])?.identifier
            == samantha.identifier)
}
@Test func unaVozGuardadaDeOtroIdiomaNoSeUsa() {
    let paulina = option("com.apple.voice.compact.es-MX.Paulina", "es-MX", 1, name: "Paulina")
    #expect(VoiceCatalog.resolve(savedID: paulina.identifier, language: "en", among: [paulina, ava])?.identifier
            == ava.identifier)
}
@Test func laEtiquetaLlevaNombreYPais() {
    #expect(VoiceCatalog.label(for: zoe) == "Zoe (Premium) — Estados Unidos")
}
@Test func lasDeSiriLoDicenEnLaEtiqueta() {
    var usableNora = nora; usableNora.isUsable = true
    #expect(VoiceCatalog.label(for: usableNora) == "Voice 4 (Siri) — Estados Unidos")
}

@Test @MainActor func lasVocesSeReleenAlDescargarOtra() async {
    let state = AppState()
    let before = state.voicesVersion
    NotificationCenter.default.post(name: AVSpeechSynthesizer.availableVoicesDidChangeNotification,
                                    object: nil)
    let deadline = ContinuousClock.now + .seconds(2)
    while ContinuousClock.now < deadline, state.voicesVersion == before {
        try? await Task.sleep(for: .milliseconds(20))
    }
    #expect(state.voicesVersion > before)
}
