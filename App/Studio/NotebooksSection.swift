import SwiftData
import SwiftUI

enum NotebookListEntry: Hashable {
    case notebook(UUID)
    /// Las líneas leídas sin cuaderno. No se puede renombrar ni borrar.
    case none
}

enum NotebookList {
    /// Por fecha de creación, la más nueva arriba, y «Sin cuaderno» siempre al final.
    static func entries(_ notebooks: [Notebook]) -> [NotebookListEntry] {
        notebooks.sorted { $0.createdAt > $1.createdAt }.map { .notebook($0.id) } + [.none]
    }
}

/// La línea guardada, con sus expresiones subrayadas.
enum ExpressionHighlight {
    /// Rangos de cada `phrase` dentro de `english`, sin distinguir mayúsculas.
    static func ranges(of phrases: [String], in english: String) -> [Range<String.Index>] {
        phrases
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .compactMap { english.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) }
    }
}
