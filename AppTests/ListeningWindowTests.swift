import SwiftUI
import Testing
@testable import Parla

@MainActor @Test func abrirLaEscuchaDosVecesUsaLaMismaVentana() {
    let windows = WindowCoordinator(studioContent: { _ in AnyView(EmptyView()) },
                                    welcomeContent: { AnyView(EmptyView()) })
    windows.showListening()
    let first = windows.listening
    windows.showListening()
    #expect(first != nil && windows.listening === first)
    #expect(first?.title == "Escuchar")
    first?.close()
}
@MainActor @Test func cerrarLaEscuchaAvisaUnaVez() {
    var closes = 0
    let windows = WindowCoordinator(studioContent: { _ in AnyView(EmptyView()) },
                                    welcomeContent: { AnyView(EmptyView()) },
                                    onListeningClose: { closes += 1 })
    windows.showListening()
    windows.listening?.close()
    #expect(closes == 1)
}
