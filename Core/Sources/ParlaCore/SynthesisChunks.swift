/// `AVSpeechSynthesizer.write` parte un texto largo en trozos (medido con Zoe:
/// ~220 caracteres, en un final de oración). Cada trozo acaba con un buffer
/// vacío, y sus marcas vuelven a contar los bytes desde 0. Esto las pasa a
/// bytes desde el principio de lo que se sintetizó, que es lo que cuenta el
/// reproductor.
public struct SynthesisChunks: Sendable, Equatable {
    /// Los bytes de audio recibidos hasta ahora.
    public private(set) var receivedBytes = 0
    /// Dónde empieza el trozo actual.
    public private(set) var chunkStart = 0
    /// Los buffers vacíos que han llegado.
    public private(set) var finishedChunks = 0

    public init() {}

    /// Un buffer de la síntesis, en bytes. 0 es el final de un trozo.
    public mutating func receive(bytes: Int) {
        if bytes == 0 {
            chunkStart = receivedBytes
            finishedChunks += 1
        } else {
            receivedBytes += bytes
        }
    }

    /// El desplazamiento de una marca del trozo actual, desde el principio.
    public func absolute(_ markerOffset: Int) -> Int {
        chunkStart + markerOffset
    }
}
