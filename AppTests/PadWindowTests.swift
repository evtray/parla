import AppKit
import SwiftData
import Testing
@testable import Parla

@MainActor @Test func escCierraSoloLaLibretaSinDialogoNiTildeAMedias() {
    func closes(keyCode: UInt16 = 53, modifiers: NSEvent.ModifierFlags = [], isPadWindow: Bool = true,
                hasSheet: Bool = false, hasMarkedText: Bool = false) -> Bool {
        PadWindow.shouldCloseOnEscape(keyCode: keyCode, modifiers: modifiers, isPadWindow: isPadWindow,
                                      hasSheet: hasSheet, hasMarkedText: hasMarkedText)
    }
    #expect(closes())
    #expect(!closes(keyCode: 12))
    #expect(!closes(modifiers: .command))
    #expect(!closes(isPadWindow: false))
    #expect(!closes(hasSheet: true))
    #expect(!closes(hasMarkedText: true))
}

/// Minimizada, la ventana no se ve pero la casilla seguiría «Abierta».
@MainActor @Test func laLibretaNoSeMinimiza() {
    #expect(!PadWindow.styleMask.contains(.miniaturizable))
    #expect(PadWindow.styleMask.contains(.closable))
}

/// ⌘H esconde la app entera: la casilla tiene que apagarse.
@MainActor @Test func esconderLaAppApagaLaCasilla() throws {
    let libreta = Libreta(store: NoteStore(container: try Persistence.makeContainer(
                              ModelConfiguration(isStoredInMemoryOnly: true))),
                          preferences: Preferences(defaults: UserDefaults(suiteName: "parla-tests-\(UUID())")!),
                          apiKey: { nil }, openStudio: { _ in })
    var seen: [Bool] = []
    let window = PadWindow(model: libreta.pad, openSettings: {}, openHistory: {},
                           onVisibilityChange: { seen.append($0) })
    NotificationCenter.default.post(name: NSApplication.didHideNotification, object: NSApp)
    #expect(seen == [false])
    withExtendedLifetime(window) {}
}

/// Ir a Ajustes o a las notas desde la libreta no puede dejarla tapando Estudio.
@MainActor @Test func irAEstudioDesdeLaLibretaAbreLaSeccion() throws {
    var opened: [StudioSection] = []
    let libreta = Libreta(store: NoteStore(container: try Persistence.makeContainer(
                              ModelConfiguration(isStoredInMemoryOnly: true))),
                          preferences: Preferences(defaults: UserDefaults(suiteName: "parla-tests-\(UUID())")!),
                          apiKey: { nil }, openStudio: { opened.append($0) })
    libreta.showStudio(.settings)
    #expect(opened == [.settings])
    #expect(!libreta.isOpen)
}
