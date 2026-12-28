import Testing
import CoreGraphics
@testable import Parla

/// Una pantalla de 1440 × 900 puntos con el origen de AppKit (abajo a la izquierda).
private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)

@Test func elRecuadroSeCentraEnElPuntero() {
    let region = ScreenContextReader.region(around: CGPoint(x: 700, y: 450), in: screen)
    #expect(region == CGRect(x: 250, y: 320, width: 900, height: 260))
}

@Test func elRecuadroNoSaleDeLaPantalla() {
    let corner = ScreenContextReader.region(around: CGPoint(x: 10, y: 890), in: screen)
    #expect(corner == CGRect(x: 0, y: 640, width: 900, height: 260))

    let small = CGRect(x: 0, y: 0, width: 600, height: 200)
    let clamped = ScreenContextReader.region(around: CGPoint(x: 300, y: 100), in: small)
    #expect(clamped == small)
}

@Test func elPunteroSeNormalizaDentroDelRecuadro() {
    let region = CGRect(x: 250, y: 320, width: 900, height: 260)
    #expect(ScreenContextReader.normalized(CGPoint(x: 700, y: 450), in: region)
            == CGPoint(x: 0.5, y: 0.5))
    #expect(ScreenContextReader.normalized(CGPoint(x: 250, y: 580), in: region)
            == CGPoint(x: 0, y: 1))
}
