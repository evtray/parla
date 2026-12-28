import Observation
import ParlaCore
import SwiftUI

/// La consulta que sale debajo de un texto de Parla: una a la vez, donde se
/// hizo doble clic. No va a la lista del panel ni al historial.
@MainActor
@Observable
final class InlineLookup {
    /// Debajo de qué texto sale.
    enum Place: Hashable {
        /// Intercalado: la oración `pair` del bloque `block`.
        case pair(block: Int, pair: Int)
        /// Bloques: un bloque del original o del resultado.
        case block(Int, ofResult: Bool)
        /// Una tabla entera: dentro no cabe.
        case table(Int)
        /// El inglés grande del historial y, en una corrección, el borrador.
        case title
        case draft
    }

    enum Content {
        case card(CardPresentation)
        /// Por qué no se mandó nada.
        case notice(String)
    }

    struct Shown {
        let place: Place
        let text: String
        let context: String?
        let content: Content
    }

    private(set) var shown: Shown?
    @ObservationIgnored let state: AppState
    @ObservationIgnored private var asking: Task<Void, Never>?

    init(state: AppState) { self.state = state }

    func lookUp(_ text: String, context: String?, at place: Place) {
        // Con dos dobles clics seguidos solo se manda el último.
        asking?.cancel()
        asking = nil
        guard !isShowing(text, context: context, at: place) else { return }
        asking = Task {
            guard let content = await state.lookUpInline(text, context: context),
                  !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.18)) {
                shown = Shown(place: place, text: text, context: context, content: content)
            }
        }
    }

    /// Lo que hace un doble clic en el texto que está en `place`.
    func asking(at place: Place) -> CardText.LookUp {
        { [self] in lookUp($0, context: $1, at: place) }
    }

    func close() {
        asking?.cancel()
        asking = nil
        withAnimation(.easeOut(duration: 0.18)) { shown = nil }
    }

    /// Ya está a la vista: pedirla otra vez solo gastaría. Una que falló, o un
    /// aviso, sí se repite.
    private func isShowing(_ text: String, context: String?, at place: Place) -> Bool {
        guard let shown, shown.place == place, shown.text == text, shown.context == context,
              case .card(let card) = shown.content else { return false }
        if case .failed = card.state { return false }
        return true
    }
}
