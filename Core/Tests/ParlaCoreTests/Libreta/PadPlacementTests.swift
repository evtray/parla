import CoreGraphics
import Testing
@testable import ParlaCore

/// Pantalla de 1440×900 con la barra de menú arriba (visibleFrame hasta 875).
private let screen = CGRect(x: 0, y: 0, width: 1440, height: 875)
private let size = CGSize(width: 760, height: 420)

private func icon(atX x: CGFloat) -> CGRect { CGRect(x: x, y: 876, width: 24, height: 24) }

@Test func centradaBajoElIcono() {
    let frame = PadPlacement.frame(size: size, below: icon(atX: 700), in: screen)
    #expect(frame == CGRect(x: 332, y: 452, width: 760, height: 420))
}

@Test func noSeSalePorLaDerecha() {
    let frame = PadPlacement.frame(size: size, below: icon(atX: 1400), in: screen)
    #expect(frame.maxX == 1440)
    #expect(frame.minX == 680)
}

@Test func noSeSalePorLaIzquierda() {
    let frame = PadPlacement.frame(size: size, below: icon(atX: 10), in: screen)
    #expect(frame.minX == 0)
}

@Test func seEncogeSiNoCabe() {
    let frame = PadPlacement.frame(size: CGSize(width: 2000, height: 1200), below: icon(atX: 700), in: screen)
    #expect(frame == CGRect(x: 0, y: 0, width: 1440, height: 872))
}

@Test func otraPantallaConOrigenDesplazado() {
    // Segunda pantalla a la derecha de la primera.
    let second = CGRect(x: 1440, y: 0, width: 1920, height: 1055)
    let frame = PadPlacement.frame(size: size, below: CGRect(x: 1500, y: 1056, width: 24, height: 24), in: second)
    #expect(frame.minX == 1440)
    #expect(frame.maxY == 1052)
}
