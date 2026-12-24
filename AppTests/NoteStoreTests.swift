import Foundation
import SwiftData
import Testing
import ParlaCore
@testable import Parla

@MainActor
private func makeStore() throws -> (NoteStore, ModelContainer) {
    let container = try Persistence.makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))
    return (NoteStore(container: container), container)
}

private func error(_ fragmento: String, _ correccion: String) -> ReviewedError {
    ReviewedError(fragmento: fragmento, ocurrencia: 1, correccion: correccion, pista: "falta una tilde",
                  categoria: .ortografia, tema: .tilde_general, porque: "r")
}

/// Lo que hace la libreta al recibir una revisión.
private func review(_ session: inout NoteSession, _ errors: [ReviewedError]) {
    let redacted = Redactor.redact(session.text)
    let ticket = session.markSent()
    session.apply(errors, redacted: redacted, sentAt: ticket, accepted: [])
}

@MainActor @Test func guardaLaNotaYSusErrores() throws {
    let (store, container) = try makeStore()
    var session = NoteSession(text: "tu tambien vienes")
    review(&session, [error("tambien", "también")])
    store.save(session, copied: true)

    let notes = try container.mainContext.fetch(FetchDescriptor<NoteRecord>())
    #expect(notes.count == 1)
    #expect(notes.first?.words == 3)
    #expect(notes.first?.copied == true)
    let errors = try container.mainContext.fetch(FetchDescriptor<ErrorRecord>())
    #expect(errors.count == 1)
    #expect(errors.first?.noteID == session.id)
    #expect(errors.first?.correccion == "también")
}

@MainActor @Test func volverAGuardarActualizaYQuitaLosErroresViejos() throws {
    let (store, container) = try makeStore()
    var session = NoteSession(text: "tu tambien vienes")
    review(&session, [error("tambien", "también")])
    store.save(session, copied: false)
    review(&session, [])
    store.save(session, copied: false)

    #expect(try container.mainContext.fetch(FetchDescriptor<NoteRecord>()).count == 1)
    #expect(try container.mainContext.fetch(FetchDescriptor<ErrorRecord>()).count == session.errors.count)
}

@MainActor @Test func elTextoSeBorraALos30Dias() throws {
    let (store, container) = try makeStore()
    let now = Date(timeIntervalSince1970: 100 * 86_400)
    let context = container.mainContext
    let old = NoteRecord(id: UUID(), createdAt: now, updatedAt: now.addingTimeInterval(-31 * 86_400),
                         text: "viejo", words: 1, reviews: 1, copied: false)
    let recent = NoteRecord(id: UUID(), createdAt: now, updatedAt: now.addingTimeInterval(-29 * 86_400),
                            text: "nuevo", words: 1, reviews: 1, copied: false)
    context.insert(old)
    context.insert(recent)
    context.insert(ErrorRecord(id: UUID(), noteID: old.id, fragmento: "a", correccion: "á", pista: "p",
                               porque: "r", sentence: "a", categoria: "ortografia", tema: "otro",
                               state: "pending", at: now))
    try context.save()

    store.purgeOldText(now: now)

    #expect(old.text == nil)
    #expect(recent.text == "nuevo")
    #expect(try context.fetch(FetchDescriptor<ErrorRecord>()).count == 1)
}

@MainActor @Test func elDiccionarioNoRepite() throws {
    let (store, _) = try makeStore()
    store.addToDictionary("Xela")
    store.addToDictionary("Xela")
    store.addToDictionary("xela")
    #expect(store.dictionary() == ["xela"])
    store.removeFromDictionary("Xela")
    #expect(store.dictionary().isEmpty)
}

@MainActor @Test func borrarLaLibretaNoTocaLoDemas() throws {
    let (store, container) = try makeStore()
    let context = container.mainContext
    context.insert(StoredCard(
        utterance: Utterance(text: "hola", startedAt: Date(timeIntervalSince1970: 3)),
        card: Card(english: "hello", why: [], vocab: [], skip: false)))
    context.insert(Notebook(name: "AFK Journey", about: ""))
    try context.save()
    var session = NoteSession(text: "tu tambien")
    review(&session, [error("tambien", "también")])
    store.save(session, copied: false)
    store.addToDictionary("chilero")

    store.deleteAll()

    #expect(try context.fetch(FetchDescriptor<NoteRecord>()).isEmpty)
    #expect(try context.fetch(FetchDescriptor<ErrorRecord>()).isEmpty)
    #expect(store.dictionary().isEmpty)
    #expect(try context.fetch(FetchDescriptor<StoredCard>()).count == 1)
    #expect(try context.fetch(FetchDescriptor<Notebook>()).count == 1)
}

/// Sin `.unique` (CloudKit no lo admite), una sincronización podría traer dos
/// filas con el mismo id: guardar no puede romperse por eso.
@MainActor @Test func unErrorRepetidoNoRompeElGuardado() throws {
    let (store, container) = try makeStore()
    var session = NoteSession(text: "tu tambien vienes")
    review(&session, [error("tambien", "también")])
    store.save(session, copied: false)
    let id = try #require(session.errors.first?.id)
    container.mainContext.insert(ErrorRecord(id: id, noteID: session.id, fragmento: "tambien", correccion: "también",
                                             pista: "p", porque: "r", sentence: "s", categoria: "ortografia",
                                             tema: "tilde_general", state: "pending", at: .now))
    try container.mainContext.save()

    store.save(session, copied: false)

    #expect(try container.mainContext.fetch(FetchDescriptor<NoteRecord>()).count == 1)
}

/// El contexto se guarda con la nota y se borra a los 30 días, como el texto.
@MainActor @Test func elContextoSeGuardaYSeBorraConElTexto() throws {
    let (store, container) = try makeStore()
    var session = NoteSession(text: "dale mano")
    session.context = "a un cliente"
    review(&session, [])
    store.save(session, copied: false)
    let note = try #require(try container.mainContext.fetch(FetchDescriptor<NoteRecord>()).first)
    #expect(note.context == "a un cliente")
    store.purgeOldText(now: .now.addingTimeInterval(31 * 86_400))
    #expect(note.context == "")
}
