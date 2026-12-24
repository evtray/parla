import Foundation
import Testing
@testable import ParlaCore

private func e(_ f: String, _ c: String) -> ReviewedError {
    ReviewedError(fragmento: f, ocurrencia: 1, correccion: c, pista: "p",
                  categoria: .ortografia, tema: .tilde_diacritica, porque: "r")
}

@Test func localizaLaOcurrenciaPedida() {
    #expect(NoteSession.locate("que", occurrence: 2, in: "que bueno que vino") == NSRange(location: 10, length: 3))
}

@Test func ocurrenciaFueraDeRango() {
    #expect(NoteSession.locate("que", occurrence: 3, in: "que bueno que vino") == nil)
    #expect(NoteSession.locate("", occurrence: 1, in: "hola") == nil)
    #expect(NoteSession.locate("hola", occurrence: 0, in: "hola") == nil)
}

@Test func rangosConEmoji() {
    var s = NoteSession(text: "😀 tambien vino")
    review(&s, [e("tambien", "también")], accepted: [])
    #expect(s.errors[0].range == NSRange(location: 3, length: 7))
}

@Test func revisionSobreTextoCambiado() {
    var s = NoteSession(text: "hola tambien")
    s.edit(range: NSRange(location: 5, length: 7), replacement: "ya")
    review(&s, [e("tambien", "también")], accepted: [])
    #expect(s.errors.count == 1)
    #expect(s.errors[0].range == nil)
}

@Test func restauraLoTapadoAntesDeBuscar() {
    let r = Redactor.redact("mandalo a ana@x.com tambien")
    var s = NoteSession(text: "mandalo a ana@x.com tambien")
    let ticket = s.markSent()
    s.apply([ReviewedError(fragmento: "⟦1⟧ tambien", ocurrencia: 1, correccion: "⟦1⟧ también", pista: "p",
                           categoria: .ortografia, tema: .tilde_general, porque: "r")],
            redacted: r, sentAt: ticket, accepted: [])
    #expect(s.errors[0].fragmento == "ana@x.com tambien")
    #expect(s.errors[0].correccion == "ana@x.com también")
    #expect(s.errors[0].range != nil)
}

@Test func descartaInformalYDiccionario() {
    var s = NoteSession(text: "que chilero, Tilde")
    review(&s, [e("chilero", "chévere"), e("Tilde", "tilde")], accepted: ["chilero", "tilde"])
    #expect(s.errors.isEmpty)
}

@Test func arregladoPorElAlSalir() {
    var s = NoteSession(text: "tu tambien")
    review(&s, [e("tambien", "también")], accepted: [])
    s.edit(range: NSRange(location: 3, length: 7), replacement: "también")
    #expect(s.cursorMoved(to: 5) == [])
    #expect(s.cursorMoved(to: 0) == [s.errors[0].id])
    #expect(s.errors[0].state == .fixedByHim)
}

@Test func intentoQueNoCoincide() {
    var s = NoteSession(text: "tu tambien")
    review(&s, [e("tambien", "también")], accepted: [])
    s.edit(range: NSRange(location: 3, length: 7), replacement: "tanbien")
    _ = s.cursorMoved(to: 0)
    #expect(s.errors[0].state == .pending)
    #expect(s.errors[0].attempted)
    s.hadItRight(s.errors[0].id)
    #expect(s.errors[0].state == .fixedByHim)
}

@Test func moverSinEditarNoEvalua() {
    var s = NoteSession(text: "tu tambien")
    review(&s, [e("tambien", "también")], accepted: [])
    _ = s.cursorMoved(to: 5)
    _ = s.cursorMoved(to: 0)
    #expect(s.errors[0].state == .pending)
    #expect(!s.errors[0].attempted)
}

@Test func comparaSinEspaciosNiMayusculaInicial() {
    #expect(NoteSession.matches(attempt: " También ", expected: "también"))
    #expect(NoteSession.matches(attempt: "Hola,  Juan", expected: "hola, Juan"))
    #expect(!NoteSession.matches(attempt: "tambien", expected: "también"))
}

@Test func editarAntesDesplazaYEncimaAgranda() {
    var s = NoteSession(text: "hola tambien")
    review(&s, [e("tambien", "también")], accepted: [])
    s.edit(range: NSRange(location: 0, length: 0), replacement: "ey ")
    #expect(s.errors[0].range == NSRange(location: 8, length: 7))
    s.edit(range: NSRange(location: 8, length: 7), replacement: "tambi")
    #expect(s.errors[0].range == NSRange(location: 8, length: 5))
    s.edit(range: NSRange(location: 15, length: 0), replacement: " ya")
    #expect(s.errors[0].range == NSRange(location: 8, length: 5))
}

@Test func segundaRevisionConservaLoResuelto() {
    var s = NoteSession(text: "tu tambien sabes q onda")
    review(&s, [item("tambien", 1, "también"), item("sabes", 1, "sabés"), item("q", 1, "que")])
    let seen = s.errors[0].id
    s.reveal(seen)
    s.notAnError(s.errors[2].id)
    review(&s, [item("tambien", 1, "también"), item("q", 1, "que"), item("onda", 1, "onda?")])
    #expect(s.reviews == 2)
    // «q» sigue como «no es error»; «sabes» pendiente se sustituyó; «tambien»
    // visto y aún en el texto se vuelve a marcar con el mismo registro.
    #expect(s.errors.map(\.fragmento) == ["q", "tambien", "onda"])
    #expect(s.errors[0].state == .notAnError)
    #expect(s.errors[1].id == seen)
    #expect(s.errors[1].state == .pending)
}

@Test func noEsErrorNoCuenta() {
    var s = NoteSession(text: "vos sabés")
    review(&s, [e("sabés", "sabes")], accepted: [])
    s.notAnError(s.errors[0].id)
    #expect(s.errors[0].state == .notAnError)
    s.close()
    #expect(s.errors[0].state == .notAnError)
}

@Test func corrigeloYaConEmoji() {
    var s = NoteSession(text: "😀 tu tambien sabes")
    review(&s, [e("tambien", "también"), e("sabes", "sabés")], accepted: [])
    let edits = s.fixAll()
    #expect(s.text == "😀 tu también sabés")
    #expect(edits.count == 2)
    #expect(edits.first?.range.location == 14)
    #expect(s.errors.allSatisfy { $0.state == .revealed })
}

@Test func cerrarRevelaLoPendiente() {
    var s = NoteSession(text: "tu tambien")
    review(&s, [e("tambien", "también")], accepted: [])
    s.close()
    #expect(s.errors[0].state == .revealed)
}

@Test func edicionConPistaBuena() {
    let edit = NoteSession.inferEdit(old: "hola", new: "hoola", hint: (NSRange(location: 1, length: 0), "o"))
    #expect(edit.range == NSRange(location: 1, length: 0))
    #expect(edit.replacement == "o")
}

@Test func edicionSinPistaOPistaMala() {
    let edit = NoteSession.inferEdit(old: "tu tambien ya", new: "tu también ya", hint: (NSRange(location: 0, length: 0), "x"))
    #expect(edit.range == NSRange(location: 8, length: 1))
    #expect(edit.replacement == "é")
    let none = NoteSession.inferEdit(old: "😀 a", new: "😀 ab", hint: nil)
    #expect(none.range == NSRange(location: 4, length: 0))
    #expect(none.replacement == "b")
}

// MARK: - Revisión final

private func review(_ s: inout NoteSession, _ items: [ReviewedError], accepted: Set<String> = []) {
    let redacted = Redactor.redact(s.text)
    let ticket = s.markSent()
    s.apply(items, redacted: redacted, sentAt: ticket, accepted: accepted)
}

private func item(_ f: String, _ n: Int, _ c: String) -> ReviewedError {
    ReviewedError(fragmento: f, ocurrencia: n, correccion: c, pista: "p",
                  categoria: .ortografia, tema: .tilde_diacritica, porque: "r")
}

@Test func noMarcaDentroDeOtraPalabra() {
    var s = NoteSession(text: "casi siempre, si puedo")
    review(&s, [item("si", 1, "sí")])
    #expect(s.errors[0].range == NSRange(location: 14, length: 2))
    _ = s.fixAll()
    #expect(s.text == "casi siempre, sí puedo")
}

@Test func noTocaLoTapado() {
    var s = NoteSession(text: "mira youtube.com/tu, tu sabes")
    review(&s, [item("tu", 1, "tú")])
    _ = s.fixAll()
    #expect(s.text == "mira youtube.com/tu, tú sabes")
}

@Test func fragmentosQueSeSolapanNoBorranTexto() {
    var s = NoteSession(text: "hola juan como estas")
    review(&s, [item("como estas", 1, "¿cómo estás?"), item("hola juan", 1, "Hola, Juan,"),
                item("juan como", 1, "Juan, ¿cómo")])
    #expect(s.errors.filter(\.overlaps).map(\.fragmento) == ["juan como"])
    #expect(!s.errors[0].overlaps)
    _ = s.fixAll()
    #expect(s.text == "Hola, Juan, ¿cómo estás?")

    var t = NoteSession(text: "si se puede")
    review(&t, [item("si se puede", 1, "¡Sí se puede!"), item("si", 1, "sí")])
    _ = t.fixAll()
    #expect(t.text == "¡Sí se puede!")
}

@Test func editarMientrasRevisaNoCambiaLaOcurrencia() {
    var s = NoteSession(text: "que bueno que vino")
    let redacted = Redactor.redact(s.text)
    let ticket = s.markSent()
    s.edit(range: NSRange(location: 0, length: 0), replacement: "que onda, ")
    s.apply([item("que", 2, "qué")], redacted: redacted, sentAt: ticket, accepted: [])
    #expect(s.errors[0].range == NSRange(location: 20, length: 3))
}

@Test func editarEncimaMientrasRevisaQuitaLaMarca() {
    var s = NoteSession(text: "hola tambien vino")
    let redacted = Redactor.redact(s.text)
    let ticket = s.markSent()
    s.edit(range: NSRange(location: 7, length: 1), replacement: "x")
    s.apply([item("tambien", 1, "también")], redacted: redacted, sentAt: ticket, accepted: [])
    #expect(s.errors.count == 1)
    #expect(s.errors[0].range == nil)
}

@Test func elMismoErrorDosVecesEnUnaRevision() {
    var s = NoteSession(text: "tambien vino y tambien comió")
    review(&s, [item("tambien", 1, "también"), item("tambien", 2, "también")])
    #expect(s.errors.count == 2)
    _ = s.fixAll()
    #expect(s.text == "también vino y también comió")
}

@Test func arregladoYOtraRevisionMarcaElOtro() {
    var s = NoteSession(text: "tambien vino y tambien comió")
    review(&s, [item("tambien", 1, "también")])
    s.edit(range: NSRange(location: 0, length: 7), replacement: "también")
    _ = s.cursorMoved(to: 20)
    #expect(s.errors[0].state == .fixedByHim)
    review(&s, [item("tambien", 1, "también")])
    #expect(s.errors.count == 2)
    #expect(s.errors[1].range == NSRange(location: 15, length: 7))
}

@Test func vistoYSigueAhiSeVuelveAMarcar() {
    var s = NoteSession(text: "tu tambien")
    review(&s, [item("tambien", 1, "también")])
    s.reveal(s.errors[0].id)
    review(&s, [item("tambien", 1, "también")])
    #expect(s.errors.count == 1)
    #expect(s.errors[0].state == .pending)
    #expect(s.errors[0].range == NSRange(location: 3, length: 7))
}

@Test func signosDeAperturaAlPrincipio() {
    var s = NoteSession(text: "hola como estas")
    review(&s, [item("como estas", 1, "¿cómo estás?")])
    s.edit(range: NSRange(location: 5, length: 0), replacement: "¿")
    s.edit(range: NSRange(location: 6, length: 4), replacement: "cómo")
    s.edit(range: NSRange(location: 11, length: 5), replacement: "estás")
    s.edit(range: NSRange(location: 16, length: 0), replacement: "?")
    #expect(s.cursorMoved(to: 17) == [])
    #expect(s.cursorMoved(to: 0) == [s.errors[0].id])
}

@Test func aVerReescritoEntero() {
    var s = NoteSession(text: "nos vemos aver")
    review(&s, [item("aver", 1, "a ver")])
    s.edit(range: NSRange(location: 10, length: 4), replacement: "")
    s.edit(range: NSRange(location: 10, length: 0), replacement: "a")
    s.edit(range: NSRange(location: 11, length: 0), replacement: " ")
    s.edit(range: NSRange(location: 12, length: 0), replacement: "ver")
    #expect(s.cursorMoved(to: 0) == [s.errors[0].id])
}

@Test func informalConPuntuacionOEntreOtras() {
    var s = NoteSession(text: "es chilero, vos")
    review(&s, [item("chilero,", 1, "chévere,"), item("es chilero", 1, "es chévere")], accepted: ["chilero"])
    #expect(s.errors.isEmpty)
    var t = NoteSession(text: "que chilero")
    review(&t, [item("que chilero", 1, "qué chévere")], accepted: ["chilero"])
    #expect(t.errors.count == 1)
}

@Test func corrigeloYaDeshechoYOtraVez() {
    var s = NoteSession(text: "tu tambien sabes")
    review(&s, [item("tambien", 1, "también"), item("sabes", 1, "sabés")])
    _ = s.fixAll()
    #expect(s.text == "tu también sabés")
    #expect(s.markable.isEmpty)
    // ⌘Z deshace las dos correcciones.
    s.edit(range: NSRange(location: 11, length: 5), replacement: "sabes")
    s.edit(range: NSRange(location: 3, length: 7), replacement: "tambien")
    #expect(s.text == "tu tambien sabes")
    #expect(s.markable.count == 2)
    _ = s.fixAll()
    #expect(s.text == "tu también sabés")
    #expect(s.errors.allSatisfy { $0.state == .revealed })
}

@Test func variasEdicionesDeUnaVez() {
    let edits = NoteSession.inferEdits(old: "ab cd", new: "Ab Cd",
                                       hints: [(NSRange(location: 3, length: 1), "C"), (NSRange(location: 0, length: 1), "A")])
    #expect(edits.map(\.replacement) == ["C", "A"])
    // Si las pistas no cuadran, una sola edición deducida.
    let fallback = NoteSession.inferEdits(old: "ab cd", new: "Ab Cd", hints: [(NSRange(location: 0, length: 1), "X")])
    #expect(fallback.count == 1)
    #expect(fallback[0].range == NSRange(location: 0, length: 4))
}

/// La lista de la libreta enseña solo lo de la última revisión; lo de antes
/// sigue en la nota (y en Estudio), pero ni se lista ni se marca.
@Test func laListaEsDeLaUltimaRevision() {
    var s = NoteSession(text: "tu tambien vienes")
    review(&s, [e("tambien", "también")])
    let first = s.errors[0].id
    s.reveal(first)
    review(&s, [e("tu", "tú")])
    #expect(s.latestErrors.map(\.fragmento) == ["tu"])
    #expect(s.errors.contains { $0.id == first })
    #expect(s.markable.allSatisfy { $0.fragmento == "tu" })
}

@Test func vistoQueSigueAhiVuelveALaLista() {
    var s = NoteSession(text: "tu tambien vienes")
    review(&s, [e("tambien", "también")])
    s.reveal(s.errors[0].id)
    review(&s, [e("tambien", "también")])
    #expect(s.latestErrors.map(\.fragmento) == ["tambien"])
}

/// Con un contexto formal, Claude marca lo demasiado informal con el tema
/// `registro`: la lista de informal aceptado no lo tapa.
@Test func loInformalEnRegistroFormalSiCuenta() {
    let registro = ReviewedError(fragmento: "vos", ocurrencia: 1, correccion: "usted",
                                 pista: "muy informal para un cliente", categoria: .redaccion,
                                 tema: .registro, porque: "r")
    var formal = NoteSession(text: "vos mandame eso")
    review(&formal, [registro], accepted: ["vos"])
    #expect(formal.errors.count == 1)
    var other = NoteSession(text: "vos mandame eso")
    review(&other, [e("vos", "usted")], accepted: ["vos"])
    #expect(other.errors.isEmpty)
}
