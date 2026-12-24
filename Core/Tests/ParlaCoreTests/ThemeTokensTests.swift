import Foundation
import Testing
@testable import ParlaCore

/// `tema/tema.json`, buscando una carpeta `tema` hermana hacia arriba desde este archivo
/// (sirve igual desde el repo que desde un worktree en `.claude/worktrees/`).
func temaJSON() -> URL? {
    var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    while dir.path != "/" {
        let candidato = dir.deletingLastPathComponent()
            .appendingPathComponent("tema/tema.json")
        if FileManager.default.fileExists(atPath: candidato.path) { return candidato }
        dir = dir.deletingLastPathComponent()
    }
    return nil
}

private func hexValue(_ texto: String) -> UInt32? {
    UInt32(texto.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16)
}

private func leerTema() throws -> [String: Any] {
    let url = try #require(temaJSON())
    let data = try Data(contentsOf: url)
    return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@Test func negroSobreBlancoEsVeintiuno() {
    #expect(abs(ThemeContrast.ratio(0x000000, 0xFFFFFF) - 21) < 0.01)
}

@Test func elAcentoEsElTexto() {
    #expect(ThemeToken.texto.hex(.light) == 0x0A0A0A)
    #expect(ThemeToken.texto.hex(.dark) == 0xF5F5F5)
    #expect(ThemeToken.fondo.hex(.dark) == 0x000000)
}

@Test(.enabled(if: temaJSON() != nil, "No está ../tema: no se compara con el tema"))
func lasFichasSonLasDelTema() throws {
    let tema = try leerTema()
    let fichas = try #require(tema["fichas"] as? [[String: Any]])
    var nombres = Set<String>()
    for ficha in fichas {
        let nombre = try #require(ficha["nombre"] as? String)
        nombres.insert(nombre)
        let token = try #require(ThemeToken(rawValue: nombre), "Falta la ficha \(nombre)")
        #expect(hexValue(try #require(ficha["oscuro"] as? String)) == token.hex(.dark), "\(nombre) oscuro")
        #expect(hexValue(try #require(ficha["claro"] as? String)) == token.hex(.light), "\(nombre) claro")
    }
    for token in ThemeToken.allCases {
        #expect(nombres.contains(token.rawValue), "\(token.rawValue) no está en tema.json")
    }
}

@Test(.enabled(if: temaJSON() != nil, "No está ../tema: no se compara con el tema"))
func losTonosDelLogoSonLosDelTema() throws {
    let tema = try leerTema()
    let familias = try #require(tema["familias"] as? [[String: Any]])
    let parla = try #require(familias.first { $0["clave"] as? String == "parla" })
    let tonos = try #require(parla["tonos"] as? [String]).compactMap(hexValue)
    #expect(tonos == BrandTones.front)
}

/// Las superficies de siempre, donde puede ir cualquier texto.
private let superficies: [ThemeToken] = [.fondo, .tarjeta, .fondoLateral, .campo]
/// Una fila elegida o bajo el puntero: ahí el texto secundario sube de `texto3` a `texto2`.
private let resaltadas: [ThemeToken] = [.seleccion, .hover]

@Test(arguments: [ThemeToken.texto, .texto2, .texto3, .peligro, .bien])
func elTextoLlegaAAEnLasSuperficies(_ token: ThemeToken) {
    for mode in [ColorMode.dark, .light] {
        for fondo in superficies {
            let ratio = ThemeContrast.ratio(token.hex(mode), fondo.hex(mode))
            #expect(ratio >= 4.5, "\(token.rawValue) sobre \(fondo.rawValue) en \(mode): \(ratio)")
        }
    }
}

// `peligro` y `bien` no se prueban en las filas resaltadas: el rojo y el verde nunca van en una fila elegida ni
// bajo el puntero.
@Test(arguments: [ThemeToken.texto, .texto2])
func elTextoLlegaAAEnUnaFilaResaltada(_ token: ThemeToken) {
    for mode in [ColorMode.dark, .light] {
        for fondo in resaltadas {
            let ratio = ThemeContrast.ratio(token.hex(mode), fondo.hex(mode))
            #expect(ratio >= 4.5, "\(token.rawValue) sobre \(fondo.rawValue) en \(mode): \(ratio)")
        }
    }
}

@Test(arguments: [ThemeToken.marcaDesliz, .marcaOrtografia, .marcaPuntuacion, .marcaRedaccion])
func lasMarcasSeLeenEnLasSuperficies(_ token: ThemeToken) {
    for mode in [ColorMode.dark, .light] {
        for fondo in [ThemeToken.fondo, .tarjeta] {
            #expect(ThemeContrast.ratio(token.hex(mode), fondo.hex(mode)) >= 4.5, "\(token) \(mode) \(fondo)")
        }
    }
}

@Test func lasCuatroMarcasSonDistintas() {
    let marcas: [ThemeToken] = [.marcaDesliz, .marcaOrtografia, .marcaPuntuacion, .marcaRedaccion]
    for mode in [ColorMode.dark, .light] {
        #expect(Set(marcas.map { $0.hex(mode) }).count == 4)
    }
}
