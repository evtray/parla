import AppKit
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
