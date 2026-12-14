import ParlaCore
import SwiftUI

/// El marco común de los paneles flotantes: un fondo continuo con borde y una
/// cabecera fija que sirve de asa.
///
/// Antes solo las tarjetas tenían fondo y la ventana era transparente: el clic
/// en los huecos entre ellas caía a la app de detrás, así que costaba agarrar
/// el panel, y el botón de cerrar quedaba al final del historial.
struct PanelChrome<Status: View, Content: View>: View {
    let title: String
    /// `nil` oculta la cruz.
    var onClose: (() -> Void)?
    /// Por qué no se puede cerrar ahora; con texto, la cruz sale desactivada.
    var closeDisabledReason: String?
    @ViewBuilder var status: () -> Status
    @ViewBuilder var content: () -> Content

    @Environment(FloatingPanelHandle.self) private var panel: FloatingPanelHandle?

    var body: some View {
        // Sólido, sin cristal: el texto se lee igual sobre cualquier app. El
        // borde `lineaFuerte` lo separa de una app del mismo color de fondo; la
        // sombra la pone macOS.
        let shape = RoundedRectangle(cornerRadius: ThemeRadius.tarjeta)
        VStack(spacing: 0) {
            header
            Rectangle()
                .fill(Color.theme(.linea))
                .frame(height: 1)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .foregroundStyle(Color.theme(.texto))
        .background(Color.theme(.fondo), in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.theme(.lineaFuerte), lineWidth: 1))
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.theme(.texto3))
                .help("Arrastra para mover el panel")
            Text(title)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
            status()
            Spacer(minLength: 8)
            if let panel {
                IconButton(panel.isExpanded
                               ? "arrow.down.right.and.arrow.up.left"
                               : "arrow.up.left.and.arrow.down.right",
                           help: panel.isExpanded ? "Volver al tamaño de antes" : "Ampliar el panel",
                           size: 24) { panel.toggleExpanded() }
            }
            if let onClose {
                IconButton("xmark", help: closeDisabledReason ?? "Cerrar el panel", size: 24,
                           action: onClose)
                    .disabled(closeDisabledReason != nil)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(height: 38)
        // Toda la franja es asa, también el título y los huecos.
        .contentShape(Rectangle())
        .gesture(WindowDragGesture())
        .simultaneousGesture(TapGesture(count: 2).onEnded { panel?.toggleExpanded() })
        .allowsWindowActivationEvents(true)
    }
}

extension PanelChrome where Status == EmptyView {
    init(title: String, onClose: (() -> Void)? = nil, closeDisabledReason: String? = nil,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, onClose: onClose, closeDisabledReason: closeDisabledReason,
                  status: { EmptyView() }, content: content)
    }
}

/// El indicador de que la escucha está encendida. No es rojo: en el tema el
/// rojo es para lo que salió mal.
struct ListeningBadge: View {
    var body: some View {
        Badge("ESCUCHANDO", tone: .strong, showsDot: true)
            // Un elemento nuevo encima del de la insignia: VoiceOver no deletrea
            // las mayúsculas.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Escuchando")
    }
}
