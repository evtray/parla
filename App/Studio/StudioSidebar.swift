import ParlaCore
import SwiftData
import SwiftUI

/// El menú lateral de Estudio, hecho a mano como el del tema: los filtros del historial, lo guardado para estudiar, los cuadernos y, abajo y
/// aparte, Ajustes. No se pliega a íconos: casi todo lo que lleva son cuadernos, y plegados serían el mismo ícono
/// repetido.
struct StudioSidebar: View {
    @Bindable var router: StudioRouter
    let store: NotebookStore

    @Query private var cards: [StoredCard]
    @Query private var notebooks: [Notebook]
    @Query private var studyItems: [StudyItem]
    @Query(filter: #Predicate<NotebookLine> { $0.isSaved }) private var savedLines: [NotebookLine]
    @State private var editing: NotebookEditing?
    @State private var pendingDeletion: PendingDeletion?

    static let width: CGFloat = 170

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    historySection
                    SidebarRow(title: StudioSection.study.title, symbol: StudioSection.study.symbol,
                               count: studyItems.count, isSelected: router.destination == .study) {
                        router.select(.study)
                    }
                    .padding(.top, 10)
                    notebooksSection
                    SidebarRow(title: StudioSection.libreta.title, symbol: StudioSection.libreta.symbol,
                               isSelected: router.destination == .libreta) {
                        router.select(.libreta)
                    }
                    .padding(.top, 10)
                }
                .padding(.vertical, 12)
            }
            .scrollIndicators(.never)
            Rectangle()
                .fill(Color.theme(.linea))
                .frame(height: 1)
            SidebarRow(title: StudioSection.settings.title, symbol: StudioSection.settings.symbol,
                       isSelected: router.destination == .settings) {
                router.select(.settings)
            }
            .padding(.vertical, 8)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(Color.theme(.fondoLateral))
        // Su fondo no sube debajo de la barra de arriba.
        .clipped()
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.theme(.linea))
                .frame(width: 1)
        }
        .sheet(item: $editing) { editing in
            NotebookEditorSheet(notebook: notebook(editing.notebookID), store: store) { self.editing = nil }
        }
        .confirmationDialog(pendingDeletion.map { "¿Borrar «\($0.name)» y todas sus líneas?" } ?? "",
                            isPresented: Binding(get: { pendingDeletion != nil },
                                                 set: { if !$0 { pendingDeletion = nil } }),
                            presenting: pendingDeletion) { deletion in
            Button("Borrar", role: .destructive) { delete(deletion.id) }
        }
    }

    // MARK: - Historial

    private var historySection: some View {
        let counts = HistoryFilter.counts(cards.map { ($0.origin, $0.isFavorite) })
        return VStack(alignment: .leading, spacing: 0) {
            SidebarHeader("Historial")
            ForEach(HistoryFilter.allCases) { filter in
                SidebarRow(title: filter.label, symbol: filter.symbol, count: counts[filter] ?? 0,
                           isSelected: router.destination == .history(filter)) {
                    router.select(.history(filter))
                }
            }
        }
    }

    // MARK: - Cuadernos

    private var notebooksSection: some View {
        // Las líneas guardadas de cada cuaderno, de una pasada; la clave `nil` son las de «Sin cuaderno».
        let counts = Dictionary(grouping: savedLines, by: { $0.notebook?.id }).mapValues(\.count)
        return VStack(alignment: .leading, spacing: 0) {
            SidebarHeader("Cuadernos") {
                IconButton("plus", help: "Nuevo cuaderno", size: 20) { editing = .new }
            }
            .padding(.top, 10)
            ForEach(NotebookList.entries(notebooks), id: \.self) { entry in
                notebookRow(entry, counts: counts)
            }
        }
    }

    @ViewBuilder
    private func notebookRow(_ entry: NotebookListEntry, counts: [UUID?: Int]) -> some View {
        let isSelected = router.destination == .notebook(entry)
        switch entry {
        case .notebook(let id):
            let name = notebook(id)?.name ?? ""
            SidebarRow(title: name, symbol: "book.closed", count: counts[id] ?? 0, isSelected: isSelected) {
                router.select(.notebook(entry))
            }
            .contextMenu {
                Button("Editar…") { editing = .edit(id) }
                Divider()
                Button("Borrar…", role: .destructive) { pendingDeletion = PendingDeletion(id: id, name: name) }
            }
        case .none:
            SidebarRow(title: "Sin cuaderno", symbol: "tray", count: counts[nil] ?? 0, isSelected: isSelected) {
                router.select(.notebook(.none))
            }
        }
    }

    private func notebook(_ id: UUID?) -> Notebook? {
        guard let id else { return nil }
        return notebooks.first { $0.id == id }
    }

    /// Estudio sale del cuaderno antes de borrarlo: el borrado corre en otro hilo y no debe quedar a la vista
    /// un cuaderno, ni sus líneas, que ya no existen.
    private func delete(_ id: UUID) {
        pendingDeletion = nil
        router.notebookDeleted(id)
        Task { await store.deleteNotebook(id) }
    }
}

/// Qué abre la hoja del cuaderno: uno nuevo o uno que ya existe.
private enum NotebookEditing: Identifiable {
    case new
    case edit(UUID)

    var id: UUID? { notebookID }

    var notebookID: UUID? {
        if case .edit(let id) = self { id } else { nil }
    }
}

/// El cuaderno que se va a borrar, con su nombre de ese momento para la pregunta.
private struct PendingDeletion {
    let id: UUID
    let name: String
}

/// La etiqueta de una sección del menú, con algo a la derecha (el `+` de Cuadernos).
private struct SidebarHeader<Trailing: View>: View {
    let title: String
    let trailing: Trailing

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 0) {
            SectionLabel(title)
            Spacer(minLength: 4)
            trailing
        }
        .frame(minHeight: 20)
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

extension SidebarHeader where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}

/// Una fila del menú: ícono, nombre y, si lo tiene, su conteo en SF Mono. Gris; al pasar el puntero o elegida, del
/// color del texto.
private struct SidebarRow: View {
    let title: String
    let symbol: String
    var count: Int?
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .frame(width: 16)
                    .accessibilityHidden(true)
                Text(title)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                if let count {
                    Text(verbatim: "\(count)")
                        .font(.figure(.caption))
                        .rowSecondaryText()
                }
            }
            .font(.callout)
            .foregroundStyle(Color.theme(isSelected || isHovered ? .texto : .texto2))
            .padding(.leading, 16)
            .padding(.trailing, 16)
            .padding(.vertical, 7)
            .selectableRow(isSelected: isSelected, showsDivider: false)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
