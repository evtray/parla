import Testing
import ParlaCore
@testable import Parla

@Test func losTonosDeLaInsigniaSonLosDelTema() {
    #expect(Badge.Tone.normal.ink == .texto2 && Badge.Tone.normal.border == .lineaFuerte)
    #expect(Badge.Tone.strong.ink == .texto && Badge.Tone.strong.border == .texto3)
    #expect(Badge.Tone.danger.ink == .peligro && Badge.Tone.danger.border == .bordePeligro)
    #expect(Badge.Tone.good.ink == .bien && Badge.Tone.good.border == .bordeBien)
    #expect(Badge.Tone.filled.ink == .fondo && Badge.Tone.filled.fill == .texto)
    #expect(Badge.Tone.normal.fill == nil)
}
