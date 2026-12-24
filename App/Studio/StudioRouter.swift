import Foundation
import Observation

enum StudioSection: Hashable, CaseIterable {
    case history, study, notebooks, libreta, settings

    var title: String {
        switch self {
        case .history: "Historial"
        case .study: "Para estudiar"
        case .notebooks: "Cuadernos"
        case .libreta: "Libreta"
        case .settings: "Ajustes"
        }
    }

    var symbol: String {
        switch self {
        case .history: "clock"
        case .study: "bookmark"
        case .notebooks: "books.vertical"
        case .libreta: "square.and.pencil"
        case .settings: "gearshape"
        }
    }
}

/// Dónde está Estudio: la barra lateral elige el destino y la lista elige
/// una frase o una línea.
enum StudioDestination: Hashable {
    case history(HistoryFilter)
    /// Lo guardado de las consultas.
    case study
    case notebook(NotebookListEntry)
    /// Las notas de la libreta.
    case libreta
    case settings
}

/// Qué se ve y qué se eligió en Estudio. Fuera de la vista para que el menú
/// emergente, el panel y ⌘, puedan abrir Estudio donde toca.
@MainActor
@Observable
final class StudioRouter {
    private(set) var destination: StudioDestination = .history(.all)
    var selectedCard: UUID?
    var selectedLine: UUID?

    /// `nil` deja el destino que hubiera: reabrir Estudio no te saca de donde
    /// estabas. «Historial» respeta el filtro si ya estás en uno.
    func open(_ section: StudioSection?) {
        switch section {
        case nil: break
        case .history:
            if case .history = destination { break }
            select(.history(.all))
        case .study: select(.study)
        case .notebooks:
            if case .notebook = destination { break }
            select(.notebook(.none))
        case .libreta: select(.libreta)
        case .settings: select(.settings)
        }
    }

    /// Cambiar de destino suelta lo que estuviera elegido.
    func select(_ destination: StudioDestination) {
        guard destination != self.destination else { return }
        self.destination = destination
        selectedCard = nil
        selectedLine = nil
    }

    /// Una frase concreta (la última del menú emergente): «Todo», porque un filtro podría esconderla, y elegida.
    func show(card id: UUID) {
        select(.history(.all))
        selectedCard = id
    }

    func cardDeleted(_ id: UUID) {
        if selectedCard == id { selectedCard = nil }
    }

    func notebookDeleted(_ id: UUID) {
        if destination == .notebook(.notebook(id)) { select(.history(.all)) }
    }
}
