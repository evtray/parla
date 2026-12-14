import ParlaCore
import SwiftUI

/// La ventana principal, como las demás apps de la suite: una barra con la marca a lo ancho, el menú lateral y, a
/// su derecha, lo que el menú eligió.
struct StudioView: View {
    @Bindable var state: AppState
    @Bindable var router: StudioRouter

    var body: some View {
        VStack(spacing: 0) {
            StudioTopBar()
            SetupBanner(setup: state.setup) { router.open(.settings) }
            HStack(spacing: 0) {
                StudioSidebar(router: router, store: state.live.notebooks)
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        // La barra sube debajo de la barra de título transparente, junto a los semáforos.
        .ignoresSafeArea(.container, edges: .top)
        .background(Color.theme(.fondo))
        .frame(minWidth: 760, minHeight: 520)
        .background {
            Button("Ajustes") { router.open(.settings) }
                .keyboardShortcut(",", modifiers: .command)
                .hidden()
        }
        .task { await state.setup.refresh() }
    }

    @ViewBuilder
    private var content: some View {
        switch router.destination {
        case .history:
            HistorySection(onHear: { state.hear($0) }, router: router)
        case .notebook(let entry):
            // Otro cuaderno es otra vista: no arrastra el estado del anterior.
            NotebookDetailView(entry: entry, store: state.live.notebooks)
                .id(entry)
        case .settings:
            SettingsSection(state: state)
        }
    }
}

/// La barra de arriba: una sola franja a lo ancho de la ventana (la columna lateral no la parte en dos), con la
/// marca a la derecha de los semáforos y una línea debajo. Toda la franja arrastra la ventana.
struct StudioTopBar: View {
    /// Los semáforos ocupan hasta x = 69 en una ventana con título; la marca va después, con aire.
    private static let trafficLightsInset: CGFloat = 84
    static let height: CGFloat = 44

    var body: some View {
        HStack(spacing: 12) {
            BrandMark()
            Spacer(minLength: 0)
        }
        .padding(.leading, Self.trafficLightsInset)
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
        .contentShape(Rectangle())
        .gesture(WindowDragGesture())
        .allowsWindowActivationEvents(true)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.theme(.linea))
                .frame(height: 1)
        }
    }
}
