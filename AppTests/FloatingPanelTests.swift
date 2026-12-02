import Testing
import AppKit
@testable import Parla

private let pantalla = NSRect(x: 0, y: 0, width: 1440, height: 875)

@Test @MainActor func ampliadoOcupaTodoElAltoUtil() {
    let marco = FloatingPanel.expandedFrame(
        from: NSRect(x: 996, y: 24, width: 420, height: 300), in: pantalla)
    #expect(marco.minY == 24)
    #expect(marco.height == pantalla.height - 48)
    #expect(marco.width == 560)
}

@Test @MainActor func ampliadoSeQuedaPegadoAlBordeDondeEstaba() {
    // A la derecha crece hacia la izquierda; a la izquierda, hacia la derecha.
    let derecha = FloatingPanel.expandedFrame(
        from: NSRect(x: 996, y: 24, width: 420, height: 300), in: pantalla)
    #expect(derecha.maxX == 1416)
    let izquierda = FloatingPanel.expandedFrame(
        from: NSRect(x: 40, y: 300, width: 420, height: 300), in: pantalla)
    #expect(izquierda.minX == 40)
}

@Test @MainActor func ampliadoNoSeSaleDeLaPantalla() {
    let fuera = FloatingPanel.expandedFrame(
        from: NSRect(x: 1300, y: 24, width: 420, height: 300), in: pantalla)
    #expect(fuera.maxX <= pantalla.maxX - 24)
    let estrecha = FloatingPanel.expandedFrame(
        from: NSRect(x: 0, y: 0, width: 420, height: 300),
        in: NSRect(x: 0, y: 0, width: 500, height: 600))
    #expect(estrecha.minX == 24)
    #expect(estrecha.width == 452)
}

@Test @MainActor func unPanelYaAnchoNoEncogeAlAmpliar() {
    let marco = FloatingPanel.expandedFrame(
        from: NSRect(x: 700, y: 24, width: 700, height: 300), in: pantalla)
    #expect(marco.width == 700)
}
