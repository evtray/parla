import Testing
import Foundation
import SwiftData
import ParlaCore
@testable import Parla

/// El esquema tal como estaba antes de la captura. Anidado en un
/// `VersionedSchema` para que la entidad se siga llamando `StoredCard`.
enum LegacySchema: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [StoredCard.self, StoredVocab.self] }

    @Model
    final class StoredCard {
        var id: UUID
        var spanish: String
        var english: String
        var why: [String]
        var createdAt: Date
        @Relationship(deleteRule: .cascade) var vocab: [StoredVocab]

        init(id: UUID, spanish: String, english: String, why: [String],
             createdAt: Date, vocab: [StoredVocab]) {
            self.id = id
            self.spanish = spanish
            self.english = english
            self.why = why
            self.createdAt = createdAt
            self.vocab = vocab
        }
    }

    @Model
    final class StoredVocab {
        var term: String
        var meaning: String

        init(term: String, meaning: String) {
            self.term = term
            self.meaning = meaning
        }
    }
}

@Test func unaBaseConElEsquemaAnteriorConservaSusTarjetas() throws {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "parla-migracion-\(UUID().uuidString).store")
    defer {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(atPath: url.path + suffix)
        }
    }

    do {
        let legacy = try ModelContainer(for: Schema(versionedSchema: LegacySchema.self),
                                        configurations: ModelConfiguration(url: url))
        let context = ModelContext(legacy)
        context.insert(LegacySchema.StoredCard(
            id: UUID(), spanish: "me da igual", english: "I don't mind.",
            why: ["\"Me da igual\" no se traduce literal."],
            createdAt: Date(timeIntervalSince1970: 7),
            vocab: [LegacySchema.StoredVocab(term: "either way", meaning: "de cualquier forma")]))
        try context.save()
    }

    let current = try Persistence.makeContainer(ModelConfiguration(url: url))
    let stored = try ModelContext(current).fetch(FetchDescriptor<StoredCard>())
    #expect(stored.count == 1)
    #expect(stored.first?.source == "me da igual")
    #expect(stored.first?.result == "I don't mind.")
    #expect(stored.first?.origin == "voice")
    #expect(stored.first?.kind == nil)
    #expect(stored.first?.isFavorite == false)
    #expect(stored.first?.vocab.first?.term == "either way")
}

@Test func unaBaseSinCuadernosAbreConLosModelosNuevos() throws {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "parla-cuadernos-\(UUID().uuidString).store")
    defer {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(atPath: url.path + suffix)
        }
    }

    do {
        let before = try ModelContainer(for: StoredCard.self,
                                        configurations: ModelConfiguration(url: url))
        let context = ModelContext(before)
        context.insert(StoredCard(
            utterance: Utterance(text: "hola", startedAt: Date(timeIntervalSince1970: 3)),
            card: Card(english: "hello", why: [], vocab: [], skip: false)))
        try context.save()
    }

    let current = try Persistence.makeContainer(ModelConfiguration(url: url))
    let context = ModelContext(current)
    #expect(try context.fetch(FetchDescriptor<StoredCard>()).first?.source == "hola")
    context.insert(Notebook(name: "AFK Journey", about: ""))
    try context.save()
    #expect(try context.fetch(FetchDescriptor<Notebook>()).count == 1)
}

@Test func unaBaseSinLibretaAbreConLosModelosNuevos() throws {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "parla-libreta-\(UUID().uuidString).store")
    defer {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(atPath: url.path + suffix)
        }
    }

    do {
        let before = try ModelContainer(for: StoredCard.self, Notebook.self, NotebookLine.self,
                                        StoredExpression.self, configurations: ModelConfiguration(url: url))
        let context = ModelContext(before)
        context.insert(StoredCard(
            utterance: Utterance(text: "hola", startedAt: Date(timeIntervalSince1970: 3)),
            card: Card(english: "hello", why: [], vocab: [], skip: false)))
        context.insert(Notebook(name: "AFK Journey", about: ""))
        try context.save()
    }

    let current = try Persistence.makeContainer(ModelConfiguration(url: url))
    let context = ModelContext(current)
    #expect(try context.fetch(FetchDescriptor<StoredCard>()).first?.source == "hola")
    #expect(try context.fetch(FetchDescriptor<Notebook>()).count == 1)
    context.insert(NoteRecord(id: UUID(), createdAt: .now, updatedAt: .now, text: "hola", words: 1,
                              reviews: 0, copied: false))
    try context.save()
    #expect(try context.fetch(FetchDescriptor<NoteRecord>()).count == 1)
}

/// La base de antes de «Para estudiar»: conserva lo que tenía, y lo guardado
/// vuelve entero al abrirla otra vez, con sus listas de verbos y partes.
@Test func unaBaseSinParaEstudiarAbreConLosModelosNuevos() async throws {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "parla-estudiar-\(UUID().uuidString).store")
    defer {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(atPath: url.path + suffix)
        }
    }

    do {
        let before = try ModelContainer(for: StoredCard.self, Notebook.self, NotebookLine.self,
                                        StoredExpression.self, NoteRecord.self, ErrorRecord.self,
                                        DictionaryWord.self, configurations: ModelConfiguration(url: url))
        let context = ModelContext(before)
        context.insert(NoteRecord(id: UUID(), createdAt: .now, updatedAt: .now, text: "hola", words: 1,
                                  reviews: 0, copied: false))
        try context.save()
    }

    let verb = LookupVerb(base: "go", spanish: "ir", tense: "Pasado simple", spanishTense: "fue / iba",
                          forms: ["go", "goes", "went", "gone", "going"], irregular: true)
    let part = LookupPart(english: "went", spanish: "se fue")
    do {
        let current = try Persistence.makeContainer(ModelConfiguration(url: url))
        #expect(try ModelContext(current).fetch(FetchDescriptor<NoteRecord>()).first?.text == "hola")
        _ = try await StudyStore(modelContainer: current).save(
            LookupCard(kind: .verb, unit: "went", lemma: "go", meaning: "se fue", verbs: [verb], parts: [part]),
            query: LookupQuery(selection: "went", context: "She went home."), meaningIndex: nil)
    }

    let reopened = ModelContext(try Persistence.makeContainer(ModelConfiguration(url: url)))
    #expect(try reopened.fetch(FetchDescriptor<NoteRecord>()).count == 1)
    let item = try #require(try reopened.fetch(FetchDescriptor<StudyItem>()).first)
    #expect(item.verbs == [verb])
    #expect(item.parts == [part])
    #expect(item.searchForms.contains("gone"))
    #expect(item.examples?.first?.sentence == "She went home.")
}
