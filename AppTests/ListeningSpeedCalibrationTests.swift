import AVFoundation
import Synchronization
import Testing
import ParlaCore
@testable import Parla

// La escala de `AVSpeechUtterance.rate` no es lineal: este test comprueba con
// una voz real que cada paso suena más o menos a lo que dice su etiqueta.
// Mide la duración por los frames que da `write`, sin reproducir nada.

private let sample = "I look forward to hearing from you. "
    + "See you soon at the office tomorrow, and bring the report."

private final class FrameCount: Sendable {
    let frames = Mutex(0)
    let continuation = Mutex<CheckedContinuation<Int, Never>?>(nil)

    func finish() {
        let total = frames.withLock { $0 }
        continuation.withLock { $0.take() }?.resume(returning: total)
    }
}

@MainActor
private func frames(at rate: Float) async -> Int {
    let synthesizer = AVSpeechSynthesizer()
    let utterance = AVSpeechUtterance(string: sample)
    utterance.voice = AVSpeechSynthesisVoice(identifier: "com.apple.voice.compact.en-US.Samantha")
        ?? AVSpeechSynthesisVoice(language: "en-US")
    utterance.rate = rate
    let count = FrameCount()
    return await withCheckedContinuation { continuation in
        count.continuation.withLock { $0 = continuation }
        synthesizer.write(utterance) { @Sendable buffer in
            let frames = Int((buffer as? AVAudioPCMBuffer)?.frameLength ?? 0)
            if frames == 0 { count.finish() } else { count.frames.withLock { $0 += frames } }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(15))
            count.finish()
        }
        // El sintetizador vive hasta que acaba la síntesis.
        withExtendedLifetime(synthesizer) {}
    }
}

@Test @MainActor func cadaPasoSuenaAproximadamenteALaVelocidadQueDice() async {
    let normal = Double(await frames(at: ListeningSpeed.x100.utteranceRate))
    #expect(normal > 0)
    for speed in ListeningSpeed.allCases {
        let measured = normal / Double(await frames(at: speed.utteranceRate))
        #expect(abs(measured / speed.rawValue - 1) <= 0.15, "\(speed.label) suena a \(measured)×")
    }
}
