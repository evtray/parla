import Foundation
import ParlaCore
import SwiftData
import Testing
@testable import Parla

private func makeStore() throws -> (StudyStore, ModelContainer) {
    let container = try Persistence.makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))
    return (StudyStore(modelContainer: container), container)
}

private func items(in container: ModelContainer) throws -> [StudyItem] {
    try ModelContext(container).fetch(FetchDescriptor<StudyItem>())
}

/// Como lo borra la vista: en su propio contexto.
private func deleteAll(in container: ModelContainer) throws {
    let context = ModelContext(container)
    for item in try context.fetch(FetchDescriptor<StudyItem>()) { context.delete(item) }
    try context.save()
}

private let go = LookupVerb(base: "go", spanish: "ir", tense: "Pasado simple", spanishTense: "fue / iba",
                            forms: ["go", "goes", "went", "gone", "going"], irregular: true)
private let wentCard = LookupCard(
    kind: .verb, unit: "went", lemma: "go", meaning: "se fue",
    sentenceTranslation: "Ella se fue a casa.", inTranslation: "se fue", verbs: [go], level: "A1")
private let wentQuery = LookupQuery(selection: "went", context: "She went home.", appName: "Orca")
private let getBack = LookupCard(kind: .word, unit: "get back to", lemma: "get back to",
                                 meaning: "responderle a alguien")

@Test func guardarCreaElItemConSuEjemplo() async throws {
    let (store, container) = try makeStore()
    let id = try await store.save(wentCard, query: wentQuery, meaningIndex: nil)
    let item = try #require(try items(in: container).first)
    #expect(item.id == id)
    #expect(item.unit == "went")
    #expect(item.lemma == "go")
    #expect(item.kind == "verb")
    #expect(item.meaning == "se fue")
    #expect(item.level == "A1")
    #expect(item.verbs == [go])
    let example = try #require(item.examples?.first)
    #expect(example.sentence == "She went home.")
    #expect(example.translation == "Ella se fue a casa.")
    #expect(example.appName == "Orca")
}

@Test func unaOracionSeGuardaConSuTraduccionComoGlosa() async throws {
    let (store, container) = try makeStore()
    let parts = [LookupPart(english: "look into", spanish: "revisar")]
    let card = LookupCard(kind: .sentence, unit: "I'll look into it.", sentenceTranslation: "Lo reviso.",
                          verbs: [go], parts: parts)
    _ = try await store.save(card, query: LookupQuery(selection: "I'll look into it."), meaningIndex: nil)
    let item = try #require(try items(in: container).first)
    #expect(item.unit == "I'll look into it.")
    #expect(item.lemma == "I'll look into it.")
    #expect(item.meaning == "Lo reviso.")
    #expect(item.parts == parts)
    // Las formas de sus verbos no la buscan: «went» no es esta oración.
    #expect(await store.candidates(for: "went").isEmpty)
}

@Test func sinContextoGuardaLaAcepcionElegidaSinEjemplo() async throws {
    let (store, container) = try makeStore()
    let card = LookupCard(kind: .word, unit: "issue", lemma: "issue", meanings: ["problema", "tema, asunto"])
    _ = try await store.save(card, query: LookupQuery(selection: "issue"), meaningIndex: 1)
    let item = try #require(try items(in: container).first)
    #expect(item.meaning == "tema, asunto")
    #expect(item.examples?.isEmpty == true)
}

@Test func lasFormasDelVerboEncuentranLaGuardada() async throws {
    let (store, _) = try makeStore()
    let id = try await store.save(wentCard, query: wentQuery, meaningIndex: nil)
    #expect(await store.candidates(for: "Gone") == [SavedSense(id: id, lemma: "go", meaning: "se fue")])
}

@Test func elBloqueEncuentraSuFormaBase() async throws {
    let (store, _) = try makeStore()
    let id = try await store.save(getBack, query: LookupQuery(selection: "get back"), meaningIndex: nil)
    #expect(await store.candidates(for: "get back to you").map(\.id) == [id])
}

/// Seleccionó solo una parte: Claude explicará el bloque, y tiene que poder
/// decir que ya está guardado.
@Test func unaParteEncuentraElBloqueGuardado() async throws {
    let (store, _) = try makeStore()
    let id = try await store.save(getBack, query: LookupQuery(selection: "get back"), meaningIndex: nil)
    #expect(await store.candidates(for: "get  back").map(\.id) == [id])
}

@Test func unaPalabraDentroDeOtraNoCuenta() async throws {
    let (store, _) = try makeStore()
    _ = try await store.save(wentCard, query: wentQuery, meaningIndex: nil)
    #expect(await store.candidates(for: "good").isEmpty)
}

@Test func lasCandidatasSonComoMuchoVeinteYLasUltimas() async throws {
    let (store, _) = try makeStore()
    for index in 0..<23 {
        _ = try await store.save(LookupCard(kind: .word, unit: "set", lemma: "set", meaning: "acepción \(index)"),
                                 query: LookupQuery(selection: "set"), meaningIndex: nil)
    }
    let found = await store.candidates(for: "set")
    #expect(found.count == 20)
    #expect(found.first?.meaning == "acepción 22")
}

@Test func anadirEjemploNoCreaOtroItem() async throws {
    let (store, container) = try makeStore()
    let id = try await store.save(wentCard, query: wentQuery, meaningIndex: nil)
    let added = try await store.addExample(
        to: id, from: LookupCard(kind: .verb, unit: "went", sentenceTranslation: "Se fueron."),
        query: LookupQuery(selection: "went", context: "They went away."))
    #expect(added)
    let stored = try items(in: container)
    #expect(stored.count == 1)
    #expect(Set(stored.first?.examples?.map(\.sentence) ?? []) == ["She went home.", "They went away."])
}

@Test func laMismaOracionNoSeGuardaDosVeces() async throws {
    let (store, container) = try makeStore()
    let id = try await store.save(wentCard, query: wentQuery, meaningIndex: nil)
    #expect(try await store.addExample(to: id, from: wentCard, query: wentQuery))
    #expect(try items(in: container).first?.examples?.count == 1)
}

/// Claude puede no reconocer la guardada: con la misma forma base y la misma
/// glosa es la misma acepción.
@Test func laMismaAcepcionSumaSuOracionEnVezDeDuplicarse() async throws {
    let (store, container) = try makeStore()
    let first = try await store.save(wentCard, query: wentQuery, meaningIndex: nil)
    let second = try await store.save(
        LookupCard(kind: .verb, unit: "gone", lemma: "Go", meaning: "Se fue"),
        query: LookupQuery(selection: "gone", context: "He is gone."), meaningIndex: nil)
    #expect(first == second)
    let stored = try items(in: container)
    #expect(stored.count == 1)
    #expect(stored.first?.examples?.count == 2)
}

@Test func anadirAUnaBorradaAvisa() async throws {
    let (store, _) = try makeStore()
    #expect(try await store.addExample(to: UUID(), from: wentCard, query: wentQuery) == false)
}

@Test func borrarSeLlevaLosEjemplos() async throws {
    let (store, container) = try makeStore()
    _ = try await store.save(wentCard, query: wentQuery, meaningIndex: nil)
    try deleteAll(in: container)
    #expect(await store.candidates(for: "went").isEmpty)
    #expect(try items(in: container).isEmpty)
    #expect(try ModelContext(container).fetch(FetchDescriptor<StudyExample>()).isEmpty)
}

@Test func elPatronSeEncuentraConOtroVerbo() async throws {
    let (store, _) = try makeStore()
    let id = try await store.save(
        LookupCard(kind: .pattern, unit: "look forward to seeing", lemma: "look forward to + -ing",
                   meaning: "tener ganas de"),
        query: LookupQuery(selection: "look forward to seeing"), meaningIndex: nil)
    #expect(await store.candidates(for: "look forward to meeting").map(\.id) == [id])
}

/// Claude explicó como oración un trozo de otra más larga: su traducción es la
/// del trozo, y pegarla a la oración entera enseñaría algo falso.
@Test func unTrozoExplicadoComoOracionNoGuardaEjemplo() async throws {
    let (store, container) = try makeStore()
    let card = LookupCard(kind: .sentence, unit: "the build failed", sentenceTranslation: "la compilación falló")
    _ = try await store.save(card, query: LookupQuery(
        selection: "the build failed", context: "We are late because the build failed."), meaningIndex: nil)
    #expect(try items(in: container).first?.examples?.isEmpty == true)
}
