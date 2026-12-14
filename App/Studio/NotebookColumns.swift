import SwiftData
import SwiftUI

/// Un cuaderno elegido en el menú lateral: la lista de sus líneas con el filtro y el buscador y, al lado, el detalle
/// de la elegida. «Sin cuaderno» funciona igual. Otro cuaderno es otra vista (`.id(entry)` en `StudioView`): el
/// filtro vuelve a «Guardadas» y la búsqueda se vacía.
struct NotebookSection: View {
    let entry: NotebookListEntry
    let store: NotebookStore
    let router: StudioRouter
    @State private var showsAll = false
    @State private var search = ""

    private var notebookID: UUID? {
        if case .notebook(let id) = entry { id } else { nil }
    }

    var body: some View {
        NotebookColumns(notebookID: notebookID, showsAll: $showsAll, search: $search,
                        store: store, router: router)
    }
}

/// Las dos columnas. Aparte de `NotebookSection` porque la consulta depende del cuaderno y del filtro.
private struct NotebookColumns: View {
    @Binding var showsAll: Bool
    @Binding var search: String
    let store: NotebookStore
    let router: StudioRouter
    /// De la más reciente a la más vieja.
    @Query private var lines: [NotebookLine]

    init(notebookID: UUID?, showsAll: Binding<Bool>, search: Binding<String>,
         store: NotebookStore, router: StudioRouter) {
        _showsAll = showsAll
        _search = search
        self.store = store
        self.router = router
        let filter: Predicate<NotebookLine>
        switch (notebookID, showsAll.wrappedValue) {
        case (let id?, false): filter = #Predicate { $0.notebook?.id == id && $0.isSaved }
        case (let id?, true): filter = #Predicate { $0.notebook?.id == id }
        case (nil, false): filter = #Predicate { $0.notebook == nil && $0.isSaved }
        case (nil, true): filter = #Predicate { $0.notebook == nil }
        }
        _lines = Query(filter: filter, sort: \.readAt, order: .reverse)
    }

    private var filtered: [NotebookLine] {
        guard !search.isEmpty else { return lines }
        return lines.filter { $0.matches(search: search) }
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
        // Un filtro, una búsqueda o una línea que se deja de guardar y sale de la lista la suelta: el detalle no
        // enseña lo que la lista ya no tiene.
        .onChange(of: visible.map(\.id), initial: true) { _, ids in
            let surviving = HistorySelection.surviving(router.selectedLine, visible: ids)
            if surviving != router.selectedLine { router.selectedLine = surviving }
        }
    }

    private func list(_ visible: [NotebookLine]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                FilterPills([(value: false, label: "Guardadas"), (value: true, label: "Todas")],
                            selection: $showsAll)
                SearchField("Buscar en el cuaderno", text: $search)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            if let empty = emptyMessage(visible) {
                EmptyLine(empty)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(visible) { line in
                            row(line)
                        }
                    }
                }
            }
        }
    }

    private func emptyMessage(_ visible: [NotebookLine]) -> String? {
        guard visible.isEmpty else { return nil }
        if lines.isEmpty { return showsAll ? "Todavía no hay líneas." : "Todavía no hay líneas guardadas." }
        return "Nada coincide con “\(search)”."
    }

    private func row(_ line: NotebookLine) -> some View {
        NotebookLineRow(line: line, isSelected: router.selectedLine == line.id)
            .onTapGesture { router.selectedLine = line.id }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { router.selectedLine = line.id }
    }

    /// Se busca entre las visibles: si la elegida salió de la lista, no se enseña aunque el cambio de la selección
    /// no haya llegado todavía.
    @ViewBuilder
    private func detail(_ visible: [NotebookLine]) -> some View {
        if let line = visible.first(where: { $0.id == router.selectedLine }) {
            NotebookLineDetail(line: line, store: store, onUnsave: { unsave(line) })
                // Otra línea empieza arriba y pide sus vecinas.
                .id(line.id)
        } else if !visible.isEmpty {
            EmptyLine("Elige una línea.")
        } else {
            // Sin líneas, el detalle queda vacío pero sigue ocupando su lado: si no, la lista se centraba.
            Color.clear
        }
    }

    private func unsave(_ line: NotebookLine) {
        let id = line.id
        // En «Guardadas» la línea se va de la lista: primero se suelta, así el detalle no pinta un modelo que está
        // cambiando. En «Todas» se queda elegida y el detalle pierde el botón.
        if !showsAll { router.selectedLine = nil }
        Task { await store.unsave(line: id) }
    }
}

/// Una línea en la lista del cuaderno: el inglés (hasta dos líneas) y, en gris, el español o «sin traducir».
private struct NotebookLineRow: View {
    let line: NotebookLine
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(line.english)
                .font(.system(.body).weight(.medium))
                .foregroundStyle(Color.theme(.texto))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(line.spanish ?? "sin traducir")
                .font(.callout)
                .foregroundStyle(Color.theme(.texto3))
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .selectableRow(isSelected: isSelected)
    }
}

/// El detalle de una línea: la de antes y la de después en gris, el inglés grande con sus expresiones marcadas, el
/// español, «Quitar» si está guardada y cada expresión con su significado.
private struct NotebookLineDetail: View {
    let line: NotebookLine
    let store: NotebookStore
    let onUnsave: () -> Void
    @State private var before: String?
    @State private var after: String?

    /// Las expresiones en seminegrita y subrayadas, del mismo color que el resto: no se leen solo por el color.
    private var highlighted: AttributedString {
        var text = AttributedString(line.english)
        for range in ExpressionHighlight.ranges(of: line.expressions.map(\.phrase), in: line.english) {
            guard let attributed = Range(range, in: text) else { continue }
            text[attributed].underlineStyle = .single
            text[attributed].font = .system(.title).weight(.semibold)
        }
        return text
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if !line.expressions.isEmpty {
                    Rectangle()
                        .fill(Color.theme(.linea))
                        .frame(height: 1)
                        .padding(.vertical, 20)
                    expressions
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 28)
            .padding(.horizontal, 34)
        }
        .task {
            let neighbors = await store.neighbors(ofLine: line.id)
            before = neighbors.before
            after = neighbors.after
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let before { neighbor(before).padding(.bottom, 8) }

            // `.title` es de 22 pt en la Mac, como el título del detalle del historial.
            Text(highlighted)
                .font(.system(.title))
                .foregroundStyle(Color.theme(.texto))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            if let after { neighbor(after).padding(.top, 8) }

            Group {
                if let spanish = line.spanish {
                    Text(spanish).foregroundStyle(Color.theme(.texto2))
                } else {
                    Text("sin traducir").foregroundStyle(Color.theme(.texto3))
                }
            }
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)

            if line.isSaved {
                Button("Quitar", action: onUnsave)
                    .buttonStyle(.outline)
                    .help("Dejar de guardar esta línea")
                    .padding(.top, 18)
            }
        }
    }

    private func neighbor(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(Color.theme(.texto3))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var expressions: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(line.expressions, id: \.phrase) { expression in
                Text("\(Text(expression.phrase).bold()): \(expression.meaning)")
                    .font(.callout)
                    .foregroundStyle(Color.theme(.texto2))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension NotebookLine {
    /// El buscador del cuaderno mira el inglés y el español.
    func matches(search: String) -> Bool {
        english.localizedStandardContains(search)
            || (spanish?.localizedStandardContains(search) ?? false)
    }
}
