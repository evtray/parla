import Foundation
import ParlaCore
import SwiftData
import Testing
@testable import Parla

/// Con su contenedor: un `@Model` suelto no puede tener relaciones.
private func item(unit: String, sentences: [String]) throws -> (StudyItem, ModelContainer) {
    let container = try Persistence.makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))
    let context = ModelContext(container)
    let item = StudyItem(card: LookupCard(kind: .word, unit: unit), meaning: "")
    context.insert(item)
    for (index, sentence) in sentences.enumerated() {
        let example = StudyExample(sentence: sentence, translation: "", appName: "")
        example.addedAt = Date(timeIntervalSince1970: Double(index))
        context.insert(example)
        example.item = item
    }
    try context.save()
    return (item, container)
}

private func underlined(_ text: AttributedString) -> [String] {
    text.runs.filter { $0.underlineStyle != nil }.map { String(text[$0.range].characters) }
}

@Test func laFilaSubrayaLaUnidadEnSuOracion() throws {
    let (item, container) = try item(unit: "get back to",
                                     sentences: ["We'll get back to you soon.", "Get back to work."])
    let text = StudyRowText.highlighted(item)
    #expect(String(text.characters) == "We'll get back to you soon.")
    #expect(underlined(text) == ["get back to"])
    withExtendedLifetime(container) {}
}

@Test func sinEjemploLaFilaEsLaUnidad() throws {
    let (item, container) = try item(unit: "issue", sentences: [])
    let text = StudyRowText.highlighted(item)
    #expect(String(text.characters) == "issue")
    #expect(underlined(text).isEmpty)
    withExtendedLifetime(container) {}
}

@Test func laFilaCuentaLosEjemplosSiHayMasDeUno() throws {
    let (none, a) = try item(unit: "went", sentences: [])
    let (one, b) = try item(unit: "went", sentences: ["She went home."])
    let (two, c) = try item(unit: "went", sentences: ["She went home.", "They went away."])
    #expect(StudyRowText.exampleCount(none) == nil)
    #expect(StudyRowText.exampleCount(one) == nil)
    #expect(StudyRowText.exampleCount(two) == "2 ejemplos")
    withExtendedLifetime((a, b, c)) {}
}
