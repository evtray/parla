import Foundation
import ParlaCore
import SwiftData

/// «Para estudiar», fuera del hilo principal.
@ModelActor
actor StudyStore {
    /// Las que viajan con una consulta: más alargarían la petición sin ayudar.
    static let candidateLimit = 20

    /// Las guardadas que podrían ser lo que se consulta, de la más reciente a
    /// la más antigua. Decide Claude: aquí basta con que compartan palabras.
    func candidates(for selection: String) -> [SavedSense] {
        let selection = StudyText.normal(selection)
        guard !selection.isEmpty else { return [] }
        return allItems()
            .filter { item in
                item.searchForms.contains { form in
                    if item.kind == LookupKind.sentence.rawValue { return form == selection }
                    return StudyText.contains(selection, form) || StudyText.contains(form, selection)
                }
            }
            .prefix(Self.candidateLimit)
            .map { SavedSense(id: $0.id, lemma: $0.lemma, meaning: $0.meaning) }
    }

    /// Guarda la tarjeta. `meaningIndex` elige una acepción de `meanings`.
    /// Si ya había una igual, le suma la oración y devuelve la que había.
    func save(_ card: LookupCard, query: LookupQuery, meaningIndex: Int?) throws -> UUID {
        let meaning = if let meaningIndex, card.meanings.indices.contains(meaningIndex) {
            card.meanings[meaningIndex]
        } else {
            card.kind == .sentence ? card.sentenceTranslation : card.meaning
        }
        let new = StudyItem(card: card, meaning: meaning)
        if let existing = allItems().first(where: { Self.isSame($0, new) }) {
            addExample(from: card, query: query, to: existing)
            try commit()
            return existing.id
        }
        modelContext.insert(new)
        addExample(from: card, query: query, to: new)
        try commit()
        return new.id
    }

    /// Falso si esa guardada ya no existe.
    func addExample(to id: UUID, from card: LookupCard, query: LookupQuery) throws -> Bool {
        guard let item = item(id) else { return false }
        addExample(from: card, query: query, to: item)
        try commit()
        return true
    }

    /// Sus ejemplos se van con ella (`deleteRule: .cascade`).
    func delete(_ id: UUID) {
        guard let item = item(id) else { return }
        modelContext.delete(item)
        do {
            try commit()
        } catch {
            Log.pipeline.error("no se pudo borrar de Para estudiar: \(error.localizedDescription)")
        }
    }

    // MARK: - Privado

    private func addExample(from card: LookupCard, query: LookupQuery, to item: StudyItem) {
        guard let sentence = query.context else { return }
        let normal = StudyText.normal(sentence)
        // Ni la oración guardada como ejemplo de sí misma, ni dos veces la misma.
        guard normal != StudyText.normal(item.unit),
              !(item.examples ?? []).contains(where: { StudyText.normal($0.sentence) == normal })
        else { return }
        let example = StudyExample(sentence: sentence, translation: card.sentenceTranslation,
                                   appName: query.appName ?? "")
        modelContext.insert(example)
        example.item = item
    }

    /// La misma acepción: misma forma base y misma glosa.
    private static func isSame(_ a: StudyItem, _ b: StudyItem) -> Bool {
        let sentence = LookupKind.sentence.rawValue
        return (a.kind == sentence) == (b.kind == sentence)
            && StudyText.normal(a.lemma) == StudyText.normal(b.lemma)
            && StudyText.normal(a.meaning) == StudyText.normal(b.meaning)
    }

    /// Lo que no se pudo guardar no se queda a medias en el contexto.
    private func commit() throws {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    private func allItems() -> [StudyItem] {
        (try? modelContext.fetch(FetchDescriptor<StudyItem>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
    }

    private func item(_ id: UUID) -> StudyItem? {
        try? modelContext.fetch(FetchDescriptor<StudyItem>(predicate: #Predicate { $0.id == id })).first
    }
}
