import Foundation
import ParlaCore
import SwiftData

/// Algo guardado en «Para estudiar»: una acepción de una palabra o bloque, un
/// patrón o una oración.
///
/// Todo tiene valor por defecto, nada es único y la relación es opcional y con
/// inversa: es lo que pide CloudKit para poder sincronizarlo más adelante.
@Model
final class StudyItem {
    var id: UUID = UUID()
    var unit: String = ""
    /// La forma base; en una oración, la oración.
    var lemma: String = ""
    /// Un `LookupKind`.
    var kind: String = ""
    var meaning: String = ""
    var level: String = ""
    var warning: String = ""
    var patternFormula: String = ""
    var patternNote: String = ""
    var verbs: [LookupVerb] = []
    var parts: [LookupPart] = []
    /// Con qué se encuentra al consultar otra vez: la unidad, la forma base y
    /// las formas de sus verbos, normalizadas con `StudyText`.
    var searchForms: [String] = []
    var createdAt: Date = Date.now
    @Relationship(deleteRule: .cascade, inverse: \StudyExample.item)
    var examples: [StudyExample]? = []
    /// Los días entre el último repaso y el siguiente; 0 si nunca se repasó.
    /// Es el de recordar el significado: escribir la palabra llevará el suyo.
    var recallInterval: Int = 0
    var recallDueAt: Date?
    @Relationship(deleteRule: .cascade, inverse: \StudyReview.item)
    var reviews: [StudyReview]? = []

    init(card: LookupCard, meaning: String) {
        self.unit = card.unit
        self.lemma = card.kind == .sentence || card.lemma.isEmpty ? card.unit : card.lemma
        self.kind = card.kind.rawValue
        self.meaning = meaning
        self.level = card.level
        self.warning = card.warning
        self.patternFormula = card.pattern.formula
        self.patternNote = card.pattern.note
        self.verbs = card.verbs
        self.parts = card.parts
        self.searchForms = StudyText.searchForms(card)
    }

    /// Los ejemplos en el orden en que se guardaron.
    var sortedExamples: [StudyExample] {
        (examples ?? []).sorted { $0.addedAt < $1.addedAt }
    }
}

/// Una oración donde apareció, con su traducción.
@Model
final class StudyExample {
    var sentence: String = ""
    var translation: String = ""
    var appName: String = ""
    var addedAt: Date = Date.now
    var item: StudyItem?

    init(sentence: String, translation: String, appName: String) {
        self.sentence = sentence
        self.translation = translation
        self.appName = appName
    }
}

/// Cómo se comparan los textos de «Para estudiar».
enum StudyText {
    /// En minúsculas, sin puntuación y con espacios simples.
    static func normal(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .split { !($0.isLetter || $0.isNumber || $0 == "'" || $0 == "-") }
            .joined(separator: " ")
    }

    /// `part` está en `whole` como palabras enteras: «go» no está en «good».
    /// Los dos, ya normalizados.
    static func contains(_ whole: String, _ part: String) -> Bool {
        !part.isEmpty && " \(whole) ".contains(" \(part) ")
    }

    static func searchForms(_ card: LookupCard) -> [String] {
        // Una oración solo se busca entera: contiene demasiadas palabras.
        guard card.kind != .sentence else { return [normal(card.unit)] }
        // «look forward to + -ing» se busca por lo de antes del «+».
        let base = card.lemma.prefix { $0 != "+" }
        let verbs = card.verbs.flatMap { [$0.base] + $0.forms }
        var seen = Set<String>()
        return ([card.unit, String(base)] + verbs).map(normal).filter { !$0.isEmpty && seen.insert($0).inserted }
    }
}
