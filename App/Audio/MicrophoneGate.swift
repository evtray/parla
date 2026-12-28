import Synchronization

/// Si el audio del micrófono llega al transcriptor. La cierran la ventana de
/// escucha y el 🔊 de una consulta mientras suenan: por altavoces, el micro oiría la voz en inglés, y el
/// transcriptor de español la convertiría en frases sin sentido.
///
/// Se lee desde el hilo de audio en cada buffer: un `Mutex`, nunca el actor
/// principal.
final class MicrophoneGate: Sendable {
    /// Quién la tiene cerrada: que termine uno no la abre mientras suene otro.
    enum Owner: Sendable { case listeningWindow, lookup }

    private let owners = Mutex<Set<Owner>>([])

    var isClosed: Bool { owners.withLock { !$0.isEmpty } }

    func set(closed isClosed: Bool, by owner: Owner = .listeningWindow) {
        owners.withLock {
            if isClosed { $0.insert(owner) } else { $0.remove(owner) }
        }
    }
}
