import ParlaCore
import SwiftUI

// Los botones del tema: una acción principal por pantalla, en píldora rellena; lo secundario en píldora con
// borde; las demás acciones, círculos de solo ícono. Desactivados, todos al 40 %.

/// La acción principal: píldora rellena del color del texto, con la letra del color del fondo.
/// **Una por pantalla.**
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration)
    }
}

private struct PrimaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(.callout.weight(.medium))
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .foregroundStyle(Color.theme(.fondo))
            .background(Color.theme(.texto), in: Capsule())
            .contentShape(Capsule())
            .opacity(opacity)
            .onHover { isHovered = $0 }
    }

    private var opacity: Double {
        guard isEnabled else { return 0.4 }
        return configuration.isPressed ? 0.75 : (isHovered ? 0.85 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

/// Lo secundario de formularios y tarjetas: píldora con borde `lineaFuerte`, sin relleno.
struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        OutlineButtonBody(configuration: configuration)
    }
}

private struct OutlineButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(.callout)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .foregroundStyle(Color.theme(.texto))
            .background(isEnabled && (isHovered || configuration.isPressed) ? Color.theme(.hover) : .clear,
                        in: Capsule())
            .overlay(Capsule().strokeBorder(Color.theme(.lineaFuerte), lineWidth: 1))
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { isHovered = $0 }
    }
}

extension ButtonStyle where Self == OutlineButtonStyle {
    static var outline: OutlineButtonStyle { OutlineButtonStyle() }
}

/// Una acción de solo ícono: un círculo con borde `lineaFuerte`. Su nombre va en la ayuda del puntero y en
/// VoiceOver. «Activado» (repetir, favorita): fondo `seleccion` y borde `texto3`.
struct IconButton: View {
    let systemImage: String
    let help: String
    var size: CGFloat = 34
    var isOn = false
    let action: () -> Void

    init(_ systemImage: String, help: String, size: CGFloat = 34, isOn: Bool = false,
         action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.help = help
        self.size = size
        self.isOn = isOn
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
        }
        .buttonStyle(IconButtonStyle(size: size, isOn: isOn))
        .help(help)
        .accessibilityLabel(help)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct IconButtonStyle: ButtonStyle {
    let size: CGFloat
    let isOn: Bool

    func makeBody(configuration: Configuration) -> some View {
        IconButtonBody(configuration: configuration, size: size, isOn: isOn)
    }
}

private struct IconButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let size: CGFloat
    let isOn: Bool
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        configuration.label
            // 15 de ícono en un círculo de 34, como `.accion` del tema; proporcional en los compactos.
            .font(.system(size: (size * 15 / 34).rounded()))
            .foregroundStyle(Color.theme(.texto))
            .frame(width: size, height: size)
            .background(fill, in: Circle())
            .overlay(Circle().strokeBorder(Color.theme(isOn ? .texto3 : .lineaFuerte), lineWidth: 1))
            .contentShape(Circle())
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { isHovered = $0 }
    }

    /// Sin relleno, para que sirva igual sobre `fondo` que sobre `tarjeta`.
    private var fill: Color {
        if isOn { return Color.theme(.seleccion) }
        return isEnabled && (isHovered || configuration.isPressed) ? Color.theme(.hover) : .clear
    }
}

/// La raya vertical entre las acciones y lo que deshace o descarta (borrar va después).
struct ActionSeparator: View {
    var body: some View {
        Rectangle()
            .fill(Color.theme(.lineaFuerte))
            .frame(width: 1, height: 20)
            .padding(.horizontal, 4)
            .accessibilityHidden(true)
    }
}
