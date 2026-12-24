import Foundation
import NaturalLanguage
import SwiftData
import ParlaCore

/// Lo que la libreta guarda en la base de Parla: notas, errores y diccionario.
@MainActor
final class NoteStore {
    /// Días que se guarda el texto completo de una nota.
    static let textRetentionDays = 30

    /// Se guarda el contenedor, no solo su contexto: un contexto cuyo
    /// contenedor se libera revienta en el siguiente `fetch`.
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init(container: ModelContainer = Persistence.container) {
        self.container = container
    }

    // MARK: - Notas

    /// Crea o actualiza la nota y sus errores. Las palabras se cuentan sobre la
    /// versión que se guarda: la última.
    func save(_ session: NoteSession, copied: Bool) {
        let id = session.id
        let now = Date.now
        let words = Self.wordCount(session.text)
        if let note = try? context.fetch(FetchDescriptor<NoteRecord>(predicate: #Predicate { $0.id == id })).first {
            note.text = session.text
            note.words = words
            note.reviews = session.reviews
            note.updatedAt = now
            note.copied = note.copied || copied
            note.context = session.context
        } else {
            let note = NoteRecord(id: id, createdAt: now, updatedAt: now, text: session.text, words: words,
                                  reviews: session.reviews, copied: copied)
            note.context = session.context
            context.insert(note)
        }

        let existing = (try? context.fetch(FetchDescriptor<ErrorRecord>(predicate: #Predicate { $0.noteID == id }))) ?? []
        // Sin `.unique`, una sincronización podría traer el mismo id dos veces.
        var byID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for error in session.errors {
            let sentence = error.range.map { LiveChecker.sentence(containing: $0, in: session.text) }
                .flatMap { $0.isEmpty ? nil : $0 } ?? error.fragmento
            if let record = byID.removeValue(forKey: error.id) {
                record.state = error.state.rawValue
                record.sentence = sentence
            } else {
                context.insert(ErrorRecord(id: error.id, noteID: id, fragmento: error.fragmento,
                                           correccion: error.correccion, pista: error.pista, porque: error.porque,
                                           sentence: sentence, categoria: error.categoria.rawValue,
                                           tema: error.tema.rawValue, state: error.state.rawValue, at: now))
            }
        }
        // Lo que una segunda revisión sustituyó ya no es de la nota.
        for stale in byID.values { context.delete(stale) }
        try? context.save()
    }

    /// Borra el texto completo de lo tocado hace más de 30 días.
    func purgeOldText(now: Date) {
        let limit = now.addingTimeInterval(-Double(Self.textRetentionDays) * 86_400)
        let old = FetchDescriptor<NoteRecord>(predicate: #Predicate { $0.updatedAt < limit && $0.text != nil })
        for note in (try? context.fetch(old)) ?? [] {
            note.text = nil
            note.context = ""
        }
        try? context.save()
    }

    // MARK: - Todo

    /// Solo lo de la libreta: tarjetas y cuadernos no se tocan.
    func deleteAll() {
        try? context.delete(model: NoteRecord.self)
        try? context.delete(model: ErrorRecord.self)
        try? context.delete(model: DictionaryWord.self)
        try? context.save()
    }

    // MARK: - Diccionario

    func dictionary() -> Set<String> {
        let words = (try? context.fetch(FetchDescriptor<DictionaryWord>())) ?? []
        return Set(words.map(\.word))
    }

    func addToDictionary(_ word: String) {
        let w = word.lowercased()
        guard !dictionary().contains(w) else { return }
        context.insert(DictionaryWord(word: w, addedAt: .now))
        try? context.save()
    }

    func removeFromDictionary(_ word: String) {
        let w = word.lowercased()
        try? context.delete(model: DictionaryWord.self, where: #Predicate { $0.word == w })
        try? context.save()
    }

    static func wordCount(_ text: String) -> Int {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex).count
    }
}
