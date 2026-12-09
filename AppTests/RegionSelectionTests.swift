import CoreGraphics
import Testing
@testable import Parla

private let grande = CGRect(x: 100, y: 300, width: 200, height: 100)
private let clic = CGRect(x: 10, y: 10, width: 2, height: 2)

@Test func soltarNoTermina() {
    var s = RegionSelection()
    #expect(s.dragEnded(grande) == .keepOpen)
    #expect(s.region == grande)
}

@Test func arrastrarOtraVezReemplazaElRecuadro() {
    var s = RegionSelection()
    _ = s.dragEnded(grande)
    let otro = CGRect(x: 0, y: 0, width: 50, height: 50)
    _ = s.dragEnded(otro)
    #expect(s.region == otro)
}

@Test func unClicConservaElRecuadro() {
    var s = RegionSelection()
    _ = s.dragEnded(grande)
    #expect(s.dragEnded(clic) == .keepOpen)
    #expect(s.dragEnded(nil) == .keepOpen)
    #expect(s.region == grande)
}

@Test func elEnterConfirmaElRecuadro() {
    var s = RegionSelection()
    _ = s.dragEnded(grande)
    #expect(s.confirm() == .finish(grande))
}

@Test func elEnterSinRecuadroNoHaceNada() {
    var s = RegionSelection()
    #expect(s.confirm() == .keepOpen)
    _ = s.dragEnded(clic)
    #expect(s.confirm() == .keepOpen)
}

@Test func escCancelaConOSinRecuadro() {
    var s = RegionSelection()
    #expect(s.cancel() == .finish(nil))
    _ = s.dragEnded(grande)
    #expect(s.cancel() == .finish(nil))
}

private let pantalla = CGRect(x: 0, y: 0, width: 1000, height: 800)
private let barra = CGSize(width: 300, height: 30)

@Test func laBarraVaDebajoSiCabe() {
    #expect(RegionSelection.barOrigin(for: grande, barSize: barra, in: pantalla) == CGPoint(x: 100, y: 262))
}

@Test func pegadoAbajoLaBarraVaEncima() {
    let abajo = CGRect(x: 100, y: 10, width: 200, height: 100)
    #expect(RegionSelection.barOrigin(for: abajo, barSize: barra, in: pantalla) == CGPoint(x: 100, y: 118))
}

@Test func casiAPantallaCompletaLaBarraVaDentro() {
    let casi = CGRect(x: 0, y: 20, width: 1000, height: 770)
    #expect(RegionSelection.barOrigin(for: casi, barSize: barra, in: pantalla) == CGPoint(x: 0, y: 28))
}

@Test func laBarraNoSeSaleDeLaPantallaPorLaDerecha() {
    let derecha = CGRect(x: 900, y: 300, width: 80, height: 100)
    #expect(RegionSelection.barOrigin(for: derecha, barSize: barra, in: pantalla).x == 700)
}

@Test func elEnterDuranteUnArrastreNoConfirmaElRecuadroViejo() {
    // Con el arrastre del trackpad, el «soltar» llega tarde: el Enter de ese
    // momento no puede enviar el recuadro de antes, que ya no es el que se ve.
    var s = RegionSelection()
    _ = s.dragEnded(grande)
    s.dragBegan()
    #expect(s.confirm() == .keepOpen)
    let otro = CGRect(x: 0, y: 0, width: 50, height: 50)
    _ = s.dragEnded(otro)
    #expect(s.confirm() == .finish(otro))
}

@Test func unClicTrasEmpezarNoBloqueaElEnter() {
    var s = RegionSelection()
    _ = s.dragEnded(grande)
    s.dragBegan()
    _ = s.dragEnded(clic)
    #expect(s.confirm() == .finish(grande))
}
