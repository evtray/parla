import AppKit
import SwiftUI
import SwiftData
import ParlaCore

/// El historial, a la derecha del menú lateral: la lista de frases con su buscador y, al lado, el detalle de la
/// elegida. El filtro lo elige el menú lateral.
struct HistorySection: View {
    /// «Escuchar»: abre la ventana con el inglés de la frase.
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
        let visible = filtered
        HStack(spacing: 0) {
            list(visible)
                .frame(minWidth: 260, idealWidth: 320, maxWidth: 320, maxHeight: .infinity)
                .overlay(alignment: .trailing) {
                    Rectangle()
                        .fill(Color.theme(.linea))
                        .frame(width: 1)
                }
            // La lista cede primero (hasta 260) y después el detalle: a 760 pt no se corta su fila de acciones.
            detail(visible)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)
        }
        // Un filtro, una búsqueda o un borrado que saca de la lista la frase elegida la suelta: el detalle no
        // enseña lo que la lista ya no tiene.
        .onChange(of: visible.map(\.id), initial: true) { _, ids in
            let surviving = HistorySelection.surviving(router.selectedCard, visible: ids)
            if surviving != router.selectedCard { router.selectedCard = surviving }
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

    private func list(_ visible: [StoredCard]) -> some View {
        VStack(spacing: 0) {
            SearchField("Buscar en tus frases", text: $search)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            if let empty = emptyMessage(visible) {
                EmptyLine(empty)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(visible) { card in
                            row(card)
                        }
                    }
                }
            }
        }
    }

    private func emptyMessage(_ visible: [StoredCard]) -> String? {
        guard visible.isEmpty else { return nil }
        if cards.isEmpty { return "Tus frases aparecerán aquí." }
        if !search.isEmpty { return "Nada coincide con “\(search)”." }
        return "Nada con este filtro."
    }

    private func row(_ card: StoredCard) -> some View {
        HistoryRow(card: card, isSelected: router.selectedCard == card.id)
            .onTapGesture { router.selectedCard = card.id }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { router.selectedCard = card.id }
            .contextMenu {
                Button("Escuchar") { onHear(card) }
                Button("Copiar el inglés") { copyEnglish(card) }
                Divider()
                Button("Borrar…", role: .destructive) { pendingDeletion = card }
            }
    }

    /// Se busca entre las visibles: si la elegida salió de la lista, no se enseña aunque el cambio de la selección
    /// no haya llegado todavía.
    @ViewBuilder
    private func detail(_ visible: [StoredCard]) -> some View {
        if let card = visible.first(where: { $0.id == router.selectedCard }) {
            HistoryDetail(card: card,
                          onHear: { onHear(card) },
                          onCopy: { copyEnglish(card) },
                          onToggleFavorite: { toggleFavorite(card) },
                          onDelete: { pendingDeletion = card })
                // Otra frase empieza arriba.
                .id(card.id)
        } else if !visible.isEmpty {
            EmptyLine("Elige una frase.")
        } else {
            // Sin frases, el detalle queda vacío pero sigue ocupando su lado: si no, la lista se centraba.
            Color.clear
        }
    }

    private func toggleFavorite(_ card: StoredCard) {
        card.isFavorite.toggle()
        try? context.save()
    }

    private func delete(_ card: StoredCard) {
        // Primero se suelta la selección: el detalle no llega a pintar un modelo borrado.
        router.cardDeleted(card.id)
        pendingDeletion = nil
        context.delete(card)
        try? context.save()
    }

    private func copyEnglish(_ card: StoredCard) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(card.englishText, forType: .string)
    }
}
