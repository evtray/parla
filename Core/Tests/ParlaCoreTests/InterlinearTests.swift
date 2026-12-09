import Testing
@testable import ParlaCore

private func p(_ s: String, _ r: String) -> InterlinearPair { InterlinearPair(source: s, result: r) }

@Test func unaFraseEsUnSoloPar() {
    #expect(Interlinear.pair(source: "Sounds good", result: "Me parece bien")
            == [.paragraph([p("Sounds good", "Me parece bien")])])
}

@Test func emparejaOracionConOracion() {
    #expect(Interlinear.pair(
        source: "It ran at 11:14 on 42 tenants. That was after the 04:15 job.",
        result: "Se ejecutó a las 11:14 en 42 cuentas. Fue después del trabajo de las 04:15.")
        == [.paragraph([p("It ran at 11:14 on 42 tenants.", "Se ejecutó a las 11:14 en 42 cuentas."),
                        p("That was after the 04:15 job.", "Fue después del trabajo de las 04:15.")])])
}

@Test func sinElMismoNumeroDeOracionesElBloqueVaEntero() {
    // Solo ese bloque: el siguiente sigue emparejado por oraciones.
    let source = "Sure, I will send you after lunch, I have to finish.\n\nSee you. Bye."
    let result = "Sure, I'll send it after lunch. I have to finish first.\n\nNos vemos. Adiós."
    #expect(Interlinear.pair(source: source, result: result) == [
        .paragraph([p("Sure, I will send you after lunch, I have to finish.",
                      "Sure, I'll send it after lunch. I have to finish first.")]),
        .paragraph([p("See you.", "Nos vemos."), p("Bye.", "Adiós.")])])
}

@Test func estructurasDistintasNoSeIntercalan() {
    #expect(Interlinear.pair(source: "- a\n- b", result: "- a") == nil)
    #expect(Interlinear.pair(source: "# T\n\nText.", result: "T. Texto.") == nil)
}

@Test func unResultadoVacioNoSeIntercala() {
    #expect(Interlinear.pair(source: "Hello there.", result: "") == nil)
}

@Test func lasListasConservanNumeroYProfundidad() {
    #expect(Interlinear.pair(source: "1. Open it.\n  - Then close it.",
                             result: "1. Ábrelo.\n  - Luego ciérralo.") == [
        .listItem(ordered: true, number: 1, depth: 0, [p("Open it.", "Ábrelo.")]),
        .listItem(ordered: false, number: nil, depth: 1, [p("Then close it.", "Luego ciérralo.")])])
}

@Test func losTitulosSeEmparejan() {
    #expect(Interlinear.pair(source: "## Reset your password", result: "## Restablece tu contraseña")
            == [.heading(level: 2, [p("Reset your password", "Restablece tu contraseña")])])
}

@Test func lasTablasEmparejanCeldaACelda() {
    let source = "| Plan | Price |\n|---|---|\n| Team | Billed annually |"
    let result = "| Plan | Precio |\n|---|---|\n| Team | Se cobra una vez al año |"
    #expect(Interlinear.pair(source: source, result: result) == [
        .table(header: [p("Plan", "Plan"), p("Price", "Precio")],
               rows: [[p("Team", "Team"), p("Billed annually", "Se cobra una vez al año")]])])
}

@Test func unaNegritaQueCruzaLaOracionDejaElBloqueEntero() {
    let source = "**Heads up. The client** pushed it back."
    let result = "**Ojo. El cliente** lo retrasó."
    #expect(Interlinear.pair(source: source, result: result) == [.paragraph([p(source, result)])])
}

@Test func unaNegritaDentroDeUnaOracionSeConserva() {
    #expect(Interlinear.pair(source: "**Backfill:** done. Nothing failed.",
                             result: "**Relleno:** hecho. Nada falló.")
            == [.paragraph([p("**Backfill:** done.", "**Relleno:** hecho."),
                            p("Nothing failed.", "Nada falló.")])])
}

@Test func losPuntosDeNumerosYAbreviaturasNoPartenLaOracion() {
    #expect(Interlinear.sentences("It costs $3.5 per seat. Use e.g. the app.")
            == ["It costs $3.5 per seat.", "Use e.g. the app."])
}

@Test func losTratamientosDelEspanolNoPartenLaOracion() {
    // Sin decirle el idioma, el tokenizador corta en «Sr.»: el bloque caería
    // entero, y con un error contrario en el inglés, emparejaría mal.
    #expect(Interlinear.pair(source: "He spoke with Mr. García yesterday. Then he left.",
                             result: "Habló con el Sr. García ayer. Luego se fue.")
            == [.paragraph([p("He spoke with Mr. García yesterday.", "Habló con el Sr. García ayer."),
                            p("Then he left.", "Luego se fue.")])])
}

@Test func losSignosDelEspanolSeRespetan() {
    #expect(Interlinear.sentences("¿Te parece bien? ¡Claro! Quedamos «mañana».")
            == ["¿Te parece bien?", "¡Claro!", "Quedamos «mañana»."])
}
