import SwiftUI
import ParlaCore

/// Lo que enseña cada botón de modo, fuera de la vista para probarlo.
struct ModeTileModel: Equatable {
    let mode: ParlaMode
    let isActive: Bool
    let shortcut: String?

    var title: String {
        switch mode {
        case .voice: "Voz"
        case .capture: "Captura"
        case .subtitles: "Subtítulos"
        case .live: "Lectura en vivo"
        }
    }

    var symbol: String {
        switch mode {
        case .voice: isActive ? "mic.fill" : "mic"
        case .capture: "crop"
        case .subtitles: isActive ? "captions.bubble.fill" : "captions.bubble"
        case .live: "text.viewfinder"
        }
    }

    /// Encendido, el estado; apagado, el atajo para encenderlo sin abrir esto.
    var caption: String {
        if isActive {
            return switch mode {
            case .voice: "Escuchando"
            case .live: "Leyendo"
            default: "Activos"
            }
        }
        return shortcut ?? "Sin atajo"
    }
}

struct ModeTile: View {
    let model: ModeTileModel
    let action: () -> Void

    var body: some View {
        TileButton(title: model.title, symbol: model.symbol, caption: model.caption,
                   isActive: model.isActive, action: action)
    }
}

/// La casilla de la libreta: no es un `ParlaMode` (no tiene permisos ni sesión).
struct LibretaTileModel: Equatable {
    let isOpen: Bool
    let shortcut: String?

    var title: String { "Libreta" }
    var symbol: String { "square.and.pencil" }
    var caption: String { isOpen ? "Abierta" : (shortcut ?? "Sin atajo") }
}

/// Una casilla del menú emergente: símbolo, nombre y una línea debajo.
struct TileButton: View {
    let title: String
    let symbol: String
    let caption: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title2)
                Text(title).font(.callout.weight(.medium))
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(isActive ? Color.theme(.fondo) : Color.theme(.texto2))
            }
            .frame(maxWidth: .infinity, minHeight: 72)
            .foregroundStyle(isActive ? Color.theme(.fondo) : Color.theme(.texto))
            .modifier(TileSurface(isActive: isActive))
            .contentShape(RoundedRectangle(cornerRadius: ThemeRadius.recuadro))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(caption)")
    }
}

/// Encendido, relleno `texto`; apagado, el recuadro del tema.
private struct TileSurface: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            content.background(Color.theme(.texto), in: RoundedRectangle(cornerRadius: ThemeRadius.recuadro))
        } else {
            content.box()
        }
    }
}
