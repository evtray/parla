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

    static var cornerRadius: CGFloat { 16 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        VStack(spacing: 0) {
            header
            Divider().opacity(0.6)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(.thickMaterial, in: shape)
        .clipShape(shape)
        .overlay {
            // Doble filo: oscuro por fuera para separarlo de lo que haya
            // detrás, claro por dentro para que no se funda con el cristal.
            shape.strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
            shape.inset(by: 1).strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .help("Arrastra para mover el panel")
            Text(title)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
            status()
            Spacer(minLength: 8)
            if let panel {
                PanelIconButton(
                    systemImage: panel.isExpanded
                        ? "arrow.down.right.and.arrow.up.left"
                        : "arrow.up.left.and.arrow.down.right",
                    help: panel.isExpanded ? "Volver al tamaño de antes" : "Ampliar el panel"
                ) { panel.toggleExpanded() }
            }
            if let onClose {
                PanelIconButton(systemImage: "xmark",
                                help: closeDisabledReason ?? "Cerrar el panel",
                                action: onClose)
                    .disabled(closeDisabledReason != nil)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(height: 38)
        .background(Color.primary.opacity(0.04))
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

/// Un botón de icono de la cabecera, con su resalte al pasar el ratón.
struct PanelIconButton: View {
    let systemImage: String
    let help: String
    let action: () -> Void

    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 24, height: 24)
                .background(Color.primary.opacity(hovering && isEnabled ? 0.1 : 0),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isEnabled ? .secondary : .quaternary)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// El indicador de que la escucha está encendida.
struct ListeningBadge: View {
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(.red).frame(width: 6, height: 6)
            Text("Escuchando").font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// El fondo de una tarjeta dentro del panel. Sólido y con filo: un material
    /// sobre otro material se ve turbio y no separa una tarjeta de la otra.
    func panelCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return background(Color(nsColor: .controlBackgroundColor).opacity(0.75), in: shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
    }
}
