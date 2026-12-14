import ParlaCore
import SwiftUI

extension View {
    /// Una fila de lista del tema: una línea `linea` arriba, `hover` bajo el puntero y, si está elegida, fondo
    /// `seleccion` con una barra de 2 pt de `texto` a la izquierda. El relleno de adentro lo pone quien la usa.
    /// Las filas del menú lateral van sin la línea de arriba (`showsDivider: false`).
    func selectableRow(isSelected: Bool, showsDivider: Bool = true) -> some View {
        modifier(SelectableRow(isSelected: isSelected, showsDivider: showsDivider))
    }

    /// El texto secundario de una fila (el español, la fecha, un conteo): `texto3` y, si la fila está elegida o bajo
    /// el puntero, `texto2`, porque `texto3` no llega a AA sobre `seleccion` ni sobre `hover`.
    func rowSecondaryText() -> some View {
        modifier(RowSecondaryText())
    }
}

extension EnvironmentValues {
    /// Verdadero dentro de una `selectableRow` elegida o bajo el puntero.
    @Entry var isRowHighlighted = false
}

struct RowSecondaryText: ViewModifier {
    @Environment(\.isRowHighlighted) private var isHighlighted

    static func token(isHighlighted: Bool) -> ThemeToken {
        isHighlighted ? .texto2 : .texto3
    }

    func body(content: Content) -> some View {
        content.foregroundStyle(Color.theme(Self.token(isHighlighted: isHighlighted)))
    }
}

private struct SelectableRow: ViewModifier {
    let isSelected: Bool
    let showsDivider: Bool
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .environment(\.isRowHighlighted, isSelected || isHovered)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background)
            .overlay(alignment: .leading) {
                if isSelected {
                    Rectangle()
                        .fill(Color.theme(.texto))
                        .frame(width: 2)
                }
            }
            .overlay(alignment: .top) {
                if showsDivider {
                    Rectangle()
                        .fill(Color.theme(.linea))
                        .frame(height: 1)
                }
            }
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        if isSelected { return Color.theme(.seleccion) }
        return isHovered ? Color.theme(.hover) : .clear
    }
}
