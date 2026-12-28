import Testing
import Foundation
@testable import Parla

@Test @MainActor func estudioAbreEnTodo() { #expect(StudioRouter().destination == .history(.all)) }

@Test @MainActor func abrirEnAjustes() {
    let r = StudioRouter(); r.open(.settings); #expect(r.destination == .settings)
}

@Test @MainActor func abrirElHistorialDesdeUnCuadernoLlevaATodo() {
    let r = StudioRouter(); r.select(.notebook(.none)); r.open(.history)
    #expect(r.destination == .history(.all))
}

@Test @MainActor func abrirElHistorialEstandoEnUnFiltroLoDeja() {
    let r = StudioRouter(); r.select(.history(.voice)); r.open(.history)
    #expect(r.destination == .history(.voice))
}

@Test @MainActor func reabrirSinSeccionNoTeMueve() {
    let r = StudioRouter(); r.select(.notebook(.none)); r.open(nil)
    #expect(r.destination == .notebook(.none))
}

@Test @MainActor func abrirCuadernosVaASinCuaderno() {
    // «Sin cuaderno» siempre existe; el router no conoce los cuadernos guardados.
    let r = StudioRouter(); r.open(.notebooks); #expect(r.destination == .notebook(.none))
}

@Test @MainActor func cambiarDeDestinoLimpiaLaSeleccion() {
    let r = StudioRouter(); r.selectedCard = UUID(); r.selectedLine = UUID()
    r.select(.history(.screen))
    #expect(r.selectedCard == nil && r.selectedLine == nil)
}

@Test @MainActor func borrarLaFraseElegidaLimpiaLaSeleccion() {
    let id = UUID(); let r = StudioRouter(); r.selectedCard = id
    r.cardDeleted(UUID()); #expect(r.selectedCard == id)
    r.cardDeleted(id); #expect(r.selectedCard == nil)
}

@Test @MainActor func borrarElCuadernoElegidoVuelveAlHistorial() {
    let id = UUID(); let r = StudioRouter(); r.select(.notebook(.notebook(id)))
    r.notebookDeleted(id); #expect(r.destination == .history(.all))
}

@Test @MainActor func borrarOtroCuadernoNoTeMueve() {
    let id = UUID(); let r = StudioRouter(); r.select(.notebook(.notebook(id)))
    r.notebookDeleted(UUID()); #expect(r.destination == .notebook(.notebook(id)))
}

@Test func lasSeccionesSiguenIgual() {
    #expect(StudioSection.notebooks.title == "Cuadernos")
    #expect(StudioSection.notebooks.symbol == "books.vertical")
}

@Test @MainActor func mostrarUnaFraseLlevaATodoYLaElige() {
    // Desde un filtro que podría esconderla: «Todo» la enseña siempre.
    let id = UUID(); let r = StudioRouter(); r.select(.history(.voice))
    r.show(card: id)
    #expect(r.destination == .history(.all))
    #expect(r.selectedCard == id)
}

@Test @MainActor func mostrarUnaFraseDesdeTodoSoloCambiaLaElegida() {
    let id = UUID(); let r = StudioRouter(); r.selectedCard = UUID()
    r.show(card: id)
    #expect(r.destination == .history(.all))
    #expect(r.selectedCard == id)
}

@Test @MainActor func mostrarUnaFraseDesdeUnCuadernoSueltaLaLinea() {
    let id = UUID(); let r = StudioRouter(); r.select(.notebook(.none)); r.selectedLine = UUID()
    r.show(card: id)
    #expect(r.destination == .history(.all))
    #expect(r.selectedCard == id && r.selectedLine == nil)
}

@Test @MainActor func abrirLaLibretaLaElige() {
    let r = StudioRouter(); r.open(.libreta); #expect(r.destination == .libreta)
}

@Test @MainActor func abrirAjustesDesdeLaLibretaSaleDeElla() {
    let r = StudioRouter(); r.open(.libreta); r.open(.settings); #expect(r.destination == .settings)
}

@Test func laSeccionParaEstudiarVaEntreHistorialYCuadernos() {
    #expect(StudioSection.allCases.prefix(3) == [.history, .study, .notebooks])
    #expect(StudioSection.study.title == "Para estudiar")
    #expect(StudioSection.study.symbol == "bookmark")
}

@Test @MainActor func abrirParaEstudiarLaElige() {
    let r = StudioRouter(); r.selectedCard = UUID(); r.open(.study)
    #expect(r.destination == .study)
    #expect(r.selectedCard == nil)
}
