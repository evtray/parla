import ParlaCore
import SwiftUI

/// La figura de Parla: cuatro cuadros de 12 × 12 en un lienzo de 24, desplazados 4 en diagonal, del más claro
/// (atrás) al más oscuro (adelante, arriba a la izquierda). Es el único lugar de la interfaz con el color de la
/// app: los mismos cuatro tonos en los dos modos.
struct BrandFigure: View {
    var side: CGFloat = 18

    /// De atrás hacia adelante: el último que se dibuja queda encima.
    private static let squares: [(offset: CGFloat, hex: UInt32)] =
        zip([12, 8, 4, 0] as [CGFloat], BrandTones.front.reversed()).map { ($0, $1) }

    var body: some View {
        let scale = side / 24
        ZStack(alignment: .topLeading) {
            ForEach(Self.squares, id: \.offset) { square in
                Rectangle()
                    .fill(Color(hex: square.hex))
                    .frame(width: 12 * scale, height: 12 * scale)
                    .offset(x: square.offset * scale, y: square.offset * scale)
            }
        }
        .frame(width: side, height: side, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}

/// La figura y «parla» en SF Mono seminegrita, en minúscula: el logo con nombre de la barra de Estudio.
struct BrandMark: View {
    @ScaledMetric(relativeTo: .callout) private var letter = 12.5

    var body: some View {
        HStack(spacing: 8) {
            BrandFigure(side: 18)
            Text(verbatim: "parla")
                .font(.system(size: letter, weight: .semibold, design: .monospaced))
                .tracking(letter * 0.02)
                .foregroundStyle(Color.theme(.texto))
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Parla")
        .accessibilityAddTraits(.isHeader)
    }
}
