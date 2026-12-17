import Foundation
import Testing
@testable import ParlaCore

@Test func tapaCorreoUrlYTelefono() {
    let r = Redactor.redact("escribime a ana@x.com o al 5555-1234, está en https://x.com/a")
    #expect(r.text == "escribime a ⟦1⟧ o al ⟦2⟧, está en ⟦3⟧")
    #expect(r.originals == ["ana@x.com", "5555-1234", "https://x.com/a"])
}

@Test func tapaNumerosLargosYClaves() {
    let r = Redactor.redact("mi DPI 2345678901234 y la clave sk-ant-api03-abcDEF123456789xyz")
    #expect(r.text == "mi DPI ⟦1⟧ y la clave ⟦2⟧")
}

@Test func dejaNumerosCortosYTextoNormal() {
    let r = Redactor.redact("voy el 2do día a las 10am, son Q50")
    #expect(r.text == "voy el 2do día a las 10am, son Q50")
    #expect(r.originals.isEmpty)
}

@Test func restauraEnFragmentos() {
    let r = Redactor.redact("mandalo a ana@x.com porfa")
    #expect(r.restore("a ⟦1⟧ por favor") == "a ana@x.com por favor")
    #expect(r.restore("⟦9⟧") == "⟦9⟧")
}

@Test func mapeaRangosAlOriginal() {
    let r = Redactor.redact("mira youtube.com/tu, tu sabes")
    #expect(r.text == "mira ⟦1⟧, tu sabes")
    // «tu» en el texto tapado empieza en 10; en el original, en 21.
    #expect(r.originalRange(for: NSRange(location: 10, length: 2)) == NSRange(location: 21, length: 2))
    // Un rango que contiene el marcador entero crece con él.
    #expect(r.originalRange(for: NSRange(location: 5, length: 3)) == NSRange(location: 5, length: 14))
    // Uno que lo parte no vale.
    #expect(r.originalRange(for: NSRange(location: 6, length: 4)) == nil)
}
