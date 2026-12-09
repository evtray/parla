import Synchronization

/// Si el audio del micrófono llega al transcriptor. La cierra la ventana de
/// escucha mientras suena: por altavoces, el micro oiría la voz en inglés, y el
/// transcriptor de español la convertiría en frases sin sentido.
///
/// Se lee desde el hilo de audio en cada buffer: un `Mutex`, nunca el actor
/// principal.
final class MicrophoneGate: Sendable {
    private let closed = Mutex(false)

    var isClosed: Bool { closed.withLock { $0 } }

    func set(closed isClosed: Bool) {
        closed.withLock { $0 = isClosed }
    }
}
