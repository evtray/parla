import AppKit
import Testing
@testable import Parla

@MainActor @Test func capsLockNoImpideLosAtajosDeEdicion() {
    #expect(EditCommands.action(key: "v", flags: [.command]) == #selector(NSText.paste(_:)))
    #expect(EditCommands.action(key: "v", flags: [.command, .capsLock]) == #selector(NSText.paste(_:)))
    #expect(EditCommands.action(key: "z", flags: [.command, .shift, .capsLock]) == Selector(("redo:")))
    #expect(EditCommands.action(key: "c", flags: [.command, .shift]) == nil)
    #expect(EditCommands.action(key: "v", flags: [.command, .option]) == nil)
}
