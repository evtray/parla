import Testing
import ParlaCore
@testable import Parla

@Test func elTextoSecundarioDeUnaFilaEsTexto3SinResaltar() {
    #expect(RowSecondaryText.token(isHighlighted: false) == .texto3)
}

@Test func elTextoSecundarioDeUnaFilaResaltadaEsTexto2() {
    #expect(RowSecondaryText.token(isHighlighted: true) == .texto2)
}

@Test func elTextoSecundarioLlegaAAElegidaOBajoElPuntero() {
    // Sobre `seleccion` y `hover`, `texto3` no llega a 4,5: por eso la fila resaltada cambia de ficha.
    let token = RowSecondaryText.token(isHighlighted: true)
    for mode in [ColorMode.dark, .light] {
        for fondo in [ThemeToken.seleccion, .hover] {
            #expect(ThemeContrast.ratio(token.hex(mode), fondo.hex(mode)) >= 4.5)
        }
    }
}
