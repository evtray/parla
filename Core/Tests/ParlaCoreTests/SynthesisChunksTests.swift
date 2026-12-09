import Testing
@testable import ParlaCore

// Medido con Zoe: un texto de más de ~220 caracteres sale en trozos de unas dos
// oraciones. Cada trozo acaba con un buffer vacío y sus marcas vuelven a 0.

@Test func lasMarcasDelPrimerTrozoConservanSuDesplazamiento() {
    var chunks = SynthesisChunks()
    chunks.receive(bytes: 4000)
    #expect(chunks.absolute(1200) == 1200)
}
@Test func trasUnBufferVacioLasMarcasSiguenDesdeLoRecibido() {
    var chunks = SynthesisChunks()
    chunks.receive(bytes: 4000)
    chunks.receive(bytes: 6000)
    chunks.receive(bytes: 0)
    chunks.receive(bytes: 500)
    #expect(chunks.absolute(0) == 10_000)
    #expect(chunks.absolute(300) == 10_300)
}
@Test func cuentaLosTrozosTerminados() {
    var chunks = SynthesisChunks()
    chunks.receive(bytes: 10)
    chunks.receive(bytes: 0)
    chunks.receive(bytes: 10)
    chunks.receive(bytes: 0)
    #expect(chunks.finishedChunks == 2)
}
