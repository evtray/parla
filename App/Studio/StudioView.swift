import SwiftUI

/// La ventana principal: el historial y los ajustes, y más adelante el repaso
/// y la práctica, como filas nuevas de la barra lateral.
struct StudioView: View {
    @Bindable var state: AppState
    @Bindable var router: StudioRouter

    /// Lo que la barra lateral muestra hoy; Task 8 la reescribe sobre `destination`.
    private var section: StudioSection {
        switch router.destination {
        case .history: .history
        case .notebook: .notebooks
        case .settings: .settings
        }
    }

    private func open(_ section: StudioSection) { router.open(section) }

    /// La lista lleva el Historial y los Cuadernos: Ajustes vive abajo, aparte.
    private var listSelection: Binding<StudioSection?> {
        Binding(get: { section },
                set: { if let section = $0 { open(section) } })
    }

    var body: some View {
        NavigationSplitView {
            List(selection: listSelection) {
                ForEach([StudioSection.history, .notebooks], id: \.self) { section in
                    Label(section.title, systemImage: section.symbol).tag(section)
                }
            }
            .safeAreaInset(edge: .bottom) {
                SidebarFooterButton(section: .settings, router: router)
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190)
        } detail: {
            VStack(spacing: 0) {
                SetupBanner(setup: state.setup) { open(.settings) }
                switch section {
                case .history: HistorySection(onHear: { state.hear($0) }, router: router)
                case .notebooks: NotebooksSection(store: state.live.notebooks)
                case .settings: SettingsSection(state: state)
                }
            }
        }
        .frame(minWidth: 760, minHeight: 520)
        .background {
            Button("Ajustes") { open(.settings) }
                .keyboardShortcut(",", modifiers: .command)
                .hidden()
        }
        .task { await state.setup.refresh() }
    }
}

private struct SidebarFooterButton: View {
    let section: StudioSection
    @Bindable var router: StudioRouter

    private var isCurrent: Bool { router.destination == .settings }

    var body: some View {
        Button { router.open(section) } label: {
            Label(section.title, systemImage: section.symbol)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(isCurrent ? Color.theme(.seleccion) : .clear,
                            in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(10)
    }
}
