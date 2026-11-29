import Testing
@testable import ParlaCore

@Test func unaFraseEsUnSoloParrafo() {
    #expect(CardMarkdown.parse("Sounds good") == [.paragraph("Sounds good")])
    #expect(CardMarkdown.isPlain(CardMarkdown.parse("Sounds good")))
}

@Test func unTextoVacioNoTieneBloques() {
    #expect(CardMarkdown.parse("  \n ") == [])
    #expect(CardMarkdown.plainText("") == "")
}

@Test func lasLineasEnBlancoSeparanParrafos() {
    #expect(CardMarkdown.parse("Uno\ndos\n\nTres")
            == [.paragraph("Uno\ndos"), .paragraph("Tres")])
}

@Test func losTitulosLlevanSuNivel() {
    #expect(CardMarkdown.parse("# Hola\n## Mundo")
            == [.heading(level: 1, text: "Hola"), .heading(level: 2, text: "Mundo")])
}

@Test func lasListasAnidadasLlevanSuProfundidad() {
    #expect(CardMarkdown.parse("- a\n  - b\n- c") == [
        .listItem(ordered: false, number: nil, depth: 0, text: "a"),
        .listItem(ordered: false, number: nil, depth: 1, text: "b"),
        .listItem(ordered: false, number: nil, depth: 0, text: "c")])
}

@Test func lasListasNumeradasConservanSuNumero() {
    #expect(CardMarkdown.parse("3. tres\n4) cuatro") == [
        .listItem(ordered: true, number: 3, depth: 0, text: "tres"),
        .listItem(ordered: true, number: 4, depth: 0, text: "cuatro")])
}

@Test func unAnioAlInicioNoEsUnaLista() {
    // Un número de cuatro cifras seguido de punto es una frase, no un ítem.
    #expect(CardMarkdown.parse("2024. Fue un buen año") == [.paragraph("2024. Fue un buen año")])
}

@Test func unaTablaSeParte() {
    let text = "| Plan | Precio |\n|---|:---:|\n| Pro | 10 |\n| Team | 25 |"
    #expect(CardMarkdown.parse(text)
            == [.table(header: ["Plan", "Precio"], rows: [["Pro", "10"], ["Team", "25"]])])
    #expect(!CardMarkdown.isPlain(CardMarkdown.parse(text)))
}

@Test func lasFilasDesigualesSeAjustanALaCabecera() {
    let text = "| a | b |\n|---|---|\n| 1 |\n| 1 | 2 | 3 |"
    #expect(CardMarkdown.parse(text)
            == [.table(header: ["a", "b"], rows: [["1", ""], ["1", "2"]])])
}

@Test func sinFilaSeparadoraNoHayTabla() {
    #expect(CardMarkdown.parse("| a | b |\n| 1 | 2 |") == [.paragraph("| a | b |\n| 1 | 2 |")])
    #expect(CardMarkdown.parse("A | B") == [.paragraph("A | B")])
}

@Test func unaTuberiaEscapadaQuedaDentroDeLaCelda() {
    #expect(CardMarkdown.parse("| a |\n|---|\n| x \\| y |")
            == [.table(header: ["a"], rows: [["x | y"]])])
}

@Test func losFinalesDeLineaDeWindowsSeParseanIgual() {
    #expect(CardMarkdown.parse("# T\r\n- a\r\n") == CardMarkdown.parse("# T\n- a\n"))
}

@Test func unaMezclaConservaElOrden() {
    let text = "# Menú\n\nElige uno:\n\n- Café\n- Té\n\n| a |\n|---|\n| 1 |"
    #expect(CardMarkdown.parse(text) == [
        .heading(level: 1, text: "Menú"), .paragraph("Elige uno:"),
        .listItem(ordered: false, number: nil, depth: 0, text: "Café"),
        .listItem(ordered: false, number: nil, depth: 0, text: "Té"),
        .table(header: ["a"], rows: [["1"]])])
}

@Test func elTextoPlanoNoLlevaSimbolos() {
    let text = "# Planes\n\n- **Pro**: 10\n\n| Plan | Precio |\n|---|---|\n| Team | 25 |\n| Free |  |"
    #expect(CardMarkdown.plainText(text) == "Planes\nPro: 10\nPlan, Precio\nTeam, 25\nFree")
}

@Test func elTextoPlanoDeUnaFraseEsLaFrase() {
    #expect(CardMarkdown.plainText("I'll send it after lunch.") == "I'll send it after lunch.")
}
