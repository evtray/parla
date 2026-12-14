import Foundation

/// Una hora de video son cientos de frases: sin filtro taparían las tarjetas
/// de voz y de captura. «Favoritas» cruza todos los orígenes.
enum HistoryFilter: String, CaseIterable, Identifiable, Hashable {
    case all, voice, screen, system, favorites

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all:       "Todo"
        case .voice:     "Voz"
        case .screen:    "Capturas"
        case .system:    "Subtítulos"
        case .favorites: "Favoritas"
        }
    }

    var symbol: String {
        switch self {
        case .all:       "tray.full"
        case .voice:     "mic"
        case .screen:    "crop"
        case .system:    "captions.bubble"
        case .favorites: "star"
        }
    }

    /// Los valores de `StoredCard.origin` coinciden con los `rawValue`.
    func includes(origin: String, isFavorite: Bool) -> Bool {
        switch self {
        case .all: true
        case .favorites: isFavorite
        default: rawValue == origin
        }
    }

    static func counts(_ cards: [(origin: String, isFavorite: Bool)]) -> [HistoryFilter: Int] {
        Dictionary(uniqueKeysWithValues: allCases.map { filter in
            (filter, cards.filter { filter.includes(origin: $0.origin, isFavorite: $0.isFavorite) }.count)
        })
    }
}
