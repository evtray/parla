import AVFoundation
import Testing
@testable import Parla

@Test func laPuertaEmpiezaAbierta() { #expect(!MicrophoneGate().isClosed) }
@Test func laPuertaSeCierraYSeAbre() {
    let gate = MicrophoneGate()
    gate.set(closed: true);  #expect(gate.isClosed)
    gate.set(closed: false); #expect(!gate.isClosed)
}
@Test func elSilencioDejaLasMuestrasACeroSinCambiarLaLongitud() throws {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024))
    buffer.frameLength = 1024
    for i in 0..<1024 { buffer.floatChannelData![0][i] = 0.5 }
    AudioConversion.silence(buffer)
    #expect(buffer.frameLength == 1024)
    #expect((0..<1024).allSatisfy { buffer.floatChannelData![0][$0] == 0 })
}

/// La ventana «Escuchar» y el 🔊 de una consulta la cierran por su cuenta: que
/// termine una no puede abrirla mientras suena la otra.
@Test func laPuertaSigueCerradaMientrasSueneAlguno() {
    let gate = MicrophoneGate()
    gate.set(closed: true, by: .listeningWindow)
    gate.set(closed: true, by: .lookup)
    gate.set(closed: false, by: .listeningWindow)
    #expect(gate.isClosed)
    gate.set(closed: false, by: .lookup)
    #expect(!gate.isClosed)
}
