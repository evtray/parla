import ParlaCore
import SwiftUI

/// Una insignia: SF Mono pequeña dentro de un borde de 1 pt, sin fondo de color y siempre con texto.
/// `strong` pide atención sin ser un problema; `danger` ya lo es; `good` es lo que salió bien;
/// `filled` va rellena del color del texto.
struct Badge: View {
    enum Tone { case normal, strong, danger, good, filled }

    let text: String
    var tone: Tone = .normal
    var systemImage: String?
    /// Un punto pequeño del color de la letra antes del texto («● ESCUCHANDO»).
    var showsDot = false

    init(_ text: String, tone: Tone = .normal, systemImage: String? = nil, showsDot: Bool = false) {
        self.text = text
        self.tone = tone
        self.systemImage = systemImage
        self.showsDot = showsDot
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ThemeRadius.insignia)
        HStack(spacing: 3) {
            if showsDot {
                Circle()
                    .fill(Color.theme(tone.ink))
                    .frame(width: 5, height: 5)
            }
            if let systemImage {
                Image(systemName: systemImage)
                    .imageScale(.small)
            }
            Text(text)
                .tracking(0.3)
        }
        .font(.label)
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .foregroundStyle(Color.theme(tone.ink))
        .background(tone.fill.map { Color.theme($0) } ?? .clear, in: shape)
        .overlay(shape.strokeBorder(Color.theme(tone.border), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

extension Badge.Tone {
    /// El color de la letra, del punto y del ícono.
    var ink: ThemeToken {
        switch self {
        case .normal: .texto2
        case .strong: .texto
        case .danger: .peligro
        case .good: .bien
        case .filled: .fondo
        }
    }

    var border: ThemeToken {
        switch self {
        case .normal: .lineaFuerte
        case .strong: .texto3
        case .danger: .bordePeligro
        case .good: .bordeBien
        case .filled: .texto
        }
    }

    /// El relleno; solo la rellena lo tiene.
    var fill: ThemeToken? {
        self == .filled ? .texto : nil
    }
}
