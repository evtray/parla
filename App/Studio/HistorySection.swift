import AppKit
import SwiftUI
import SwiftData
import ParlaCore

struct HistorySection: View {
    /// «Escuchar»: abre la ventana con el inglés de la fila.
    let onHear: (StoredCard) -> Void
    let router: StudioRouter
    @Environment(\.modelContext) private var context
    @Query(sort: \StoredCard.createdAt, order: .reverse) private var cards: [StoredCard]
    @State private var search = ""
    @State private var pendingDeletion: StoredCard?

    private var filter: HistoryFilter {
        if case .history(let f) = router.destination { f } else { .all }
    }

    private var filtered: [StoredCard] {
        let visible = cards.filter {
            filter.includes(origin: $0.origin, isFavorite: $0.isFavorite)
        }
        guard !search.isEmpty else { return visible }
        return visible.filter { $0.matches(search: search) }
    }

    var body: some View {
        VStack(spacing: 0) {
            SearchField("Buscar en tus frases", text: $search)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            results
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .confirmationDialog("¿Borrar esta frase?",
                            isPresented: Binding(get: { pendingDeletion != nil },
                                                 set: { if !$0 { pendingDeletion = nil } }),
                            presenting: pendingDeletion) { card in
            Button("Borrar", role: .destructive) { delete(card) }
        } message: { _ in
            Text("No se puede deshacer.")
        }
    }

    /// El filtro lo elige el menú lateral de Estudio.
    @ViewBuilder
    private var results: some View {
        if cards.isEmpty {
            ContentUnavailableView(
                "Tus frases aparecerán aquí",
                systemImage: "character.bubble",
                description: Text("Cada traducción, captura o subtítulo se guarda en el historial."))
        } else if filtered.isEmpty, !search.isEmpty {
            ContentUnavailableView.search(text: search)
        } else if filtered.isEmpty {
            ContentUnavailableView("Nada con este filtro",
                                   systemImage: "line.3.horizontal.decrease.circle")
        } else {
            List(filtered) { card in
                HistoryRow(card: card) { toggleFavorite(card) }
                    .contextMenu {
                        Button("Escuchar") { onHear(card) }
                        Button("Copiar el inglés") { copyEnglish(card) }
                        Divider()
                        Button("Borrar…", role: .destructive) { pendingDeletion = card }
                    }
            }
        }
    }

    private func toggleFavorite(_ card: StoredCard) {
        card.isFavorite.toggle()
        try? context.save()
    }

    private func delete(_ card: StoredCard) {
        context.delete(card)
        try? context.save()
        pendingDeletion = nil
    }

    private func copyEnglish(_ card: StoredCard) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(card.englishText, forType: .string)
    }
}
