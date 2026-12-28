import AppKit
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
            // Los fondos de abajo no suben debajo de la barra: tocan el borde de la zona segura de la barra de
            // título y, sin recortar, la tapaban.
            .clipped()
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
            HistorySection(onHear: { state.hear($0) }, makeLookup: { InlineLookup(state: state) },
                           router: router)
        case .study:
            StudySection(onHear: { state.say($0) })
        case .notebook(let entry):
            // Otro cuaderno es otra vista: no arrastra el estado del anterior.
            NotebookSection(entry: entry, store: state.live.notebooks, router: router)
                .id(entry)
        case .libreta:
            LibretaSection()
        case .settings:
            SettingsSection(state: state)
        }
    }
}

/// La barra de arriba: una sola franja a lo ancho de la ventana (la columna lateral no la parte en dos), con la
/// marca a la derecha de los semáforos y una línea debajo. Tiene el alto de la barra de título del sistema, así la
/// marca queda en la misma línea que los semáforos, como en PrintVault; toda la franja arrastra la ventana.
struct StudioTopBar: View {
    /// Lo que mide una ventana con título y sin barra de herramientas en macOS 26, hasta leer la de verdad.
    @State private var titlebar = TitlebarMetrics(height: 32, buttonsMaxX: 69)

    var body: some View {
        HStack(spacing: 12) {
            BrandMark()
            Spacer(minLength: 0)
        }
        // 15 pt de aire después del botón verde.
        .padding(.leading, titlebar.buttonsMaxX + 15)
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity)
        .frame(height: titlebar.height)
        .contentShape(Rectangle())
        .gesture(WindowDragGesture())
        // La barra tapa a la de título, así que el doble clic se hace aquí, como lo pide Ajustes del Sistema.
        .simultaneousGesture(TapGesture(count: 2).onEnded { titlebarDoubleClicked() })
        .allowsWindowActivationEvents(true)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.theme(.linea))
                .frame(height: 1)
        }
        .background(TitlebarReader(metrics: $titlebar))
    }

    private func titlebarDoubleClicked() {
        guard let window = NSApp.keyWindow else { return }
        switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
        case "Minimize": window.performMiniaturize(nil)
        case "None": break
        default: window.performZoom(nil)
        }
    }
}

/// El alto de la barra de título y dónde terminan los semáforos, en puntos de la ventana.
struct TitlebarMetrics: Equatable {
    var height: CGFloat
    var buttonsMaxX: CGFloat
}

/// Lee de la ventana su barra de título al entrar en ella.
private struct TitlebarReader: NSViewRepresentable {
    @Binding var metrics: TitlebarMetrics

    func makeNSView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.onRead = { metrics = $0 }
        return view
    }

    func updateNSView(_ nsView: ReaderView, context: Context) {
        nsView.onRead = { metrics = $0 }
    }

    final class ReaderView: NSView {
        var onRead: ((TitlebarMetrics) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // En la vuelta siguiente: la ventana ya acomodó los semáforos y SwiftUI no está a media actualización.
            DispatchQueue.main.async { [weak self] in self?.read() }
        }

        private func read() {
            guard let window, let content = window.contentView,
                  let zoom = window.standardWindowButton(.zoomButton) else { return }
            window.layoutIfNeeded()
            let height = content.bounds.height - window.contentLayoutRect.height
            let buttons = zoom.convert(zoom.bounds, to: nil)
            guard height > 0, buttons.maxX > 0 else { return }
            onRead?(TitlebarMetrics(height: height, buttonsMaxX: buttons.maxX))
        }
    }
}
