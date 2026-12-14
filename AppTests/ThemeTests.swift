import Testing
import AppKit
import ParlaCore
@testable import Parla

/// Resuelve un color dinámico en una apariencia y devuelve su RGB de 8 bits.
private func rgb(_ color: NSColor, _ name: NSAppearance.Name) throws -> UInt32 {
    var resolved: NSColor?
    NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
        resolved = color.usingColorSpace(.sRGB)
    }
    let c = try #require(resolved)
    func byte(_ v: CGFloat) -> UInt32 { UInt32((v * 255).rounded()) }
    return byte(c.redComponent) << 16 | byte(c.greenComponent) << 8 | byte(c.blueComponent)
}

@Test func elAcentoDelCatalogoEsLaFichaTexto() throws {
    let named = try #require(NSColor(named: "AccentColor"))
    #expect(try rgb(named, .aqua) == 0x0A0A0A)
    #expect(try rgb(named, .darkAqua) == 0xF5F5F5)
}

@Test func lasFichasCambianConLaApariencia() throws {
    let fondo = NSColor.theme(.fondo)
    #expect(try rgb(fondo, .darkAqua) == 0x000000)
    #expect(try rgb(fondo, .aqua) == 0xFFFFFF)
}
