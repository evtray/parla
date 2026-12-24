import Foundation

/// Una acepción que ya está en «Para estudiar». Va con la petición para que
/// Claude diga si la de ahora es la misma: la glosa cambia un poco cada vez y
/// no sirve para comparar.
public struct SavedSense: Sendable, Equatable {
    public let id: UUID
    public let lemma: String
    public let meaning: String

    public init(id: UUID, lemma: String, meaning: String) {
        self.id = id
        self.lemma = lemma
        self.meaning = meaning
    }
}

/// Lo que se consulta: lo seleccionado y, si se pudo leer, su oración.
public struct LookupQuery: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let selection: String
    public let context: String?
    public let appName: String?
    public let askedAt: Date
    public let savedSenses: [SavedSense]

    public init(id: UUID = UUID(), selection: String, context: String? = nil,
                appName: String? = nil, askedAt: Date = Date(), savedSenses: [SavedSense] = []) {
        self.id = id
        self.selection = selection
        self.context = context
        self.appName = appName
        self.askedAt = askedAt
        self.savedSenses = savedSenses
    }
}

public enum LookupKind: String, Sendable, Codable, CaseIterable {
    case word, verb, pattern, sentence, skip
}

public struct LookupVerb: Sendable, Codable, Equatable, Hashable {
    public let base: String
    public let spanish: String
    /// El nombre del tiempo en español: «Pasado simple».
    public let tense: String
    /// Cómo se dice ese tiempo en español: «fue / iba».
    public let spanishTense: String
    /// base, -s, pasado, participio, -ing.
    public let forms: [String]
    public let irregular: Bool

    public init(base: String, spanish: String, tense: String, spanishTense: String,
                forms: [String], irregular: Bool) {
        self.base = base
        self.spanish = spanish
        self.tense = tense
        self.spanishTense = spanishTense
        self.forms = forms
        self.irregular = irregular
    }
}

public struct LookupPart: Sendable, Codable, Equatable, Hashable {
    public let english: String
    public let spanish: String

    public init(english: String, spanish: String) {
        self.english = english
        self.spanish = spanish
    }
}

public struct LookupPattern: Sendable, Codable, Equatable {
    public let formula: String
    public let note: String

    public init(formula: String = "", note: String = "") {
        self.formula = formula
        self.note = note
    }
}

/// La respuesta. Lo que un caso no usa llega vacío (`""`, `[]`, `-1`) y no
/// ausente: el esquema estricto exige todos los campos.
public struct LookupCard: Sendable, Codable, Equatable {
    public let kind: LookupKind
    /// Lo que se explica: la selección, o el bloque mayor que la contiene.
    public let unit: String
    /// La forma base: «go» para «went».
    public let lemma: String
    public let meaning: String
    /// Solo sin oración: hasta tres acepciones, la más frecuente primero.
    public let meanings: [String]
    public let sentenceTranslation: String
    public let inTranslation: String
    public let verbs: [LookupVerb]
    public let pattern: LookupPattern
    public let parts: [LookupPart]
    public let warning: String
    public let level: String
    /// El número de la guardada con la misma acepción, o −1.
    public let savedSense: Int

    public init(kind: LookupKind, unit: String, lemma: String = "", meaning: String = "",
                meanings: [String] = [], sentenceTranslation: String = "", inTranslation: String = "",
                verbs: [LookupVerb] = [], pattern: LookupPattern = LookupPattern(),
                parts: [LookupPart] = [], warning: String = "", level: String = "",
                savedSense: Int = -1) {
        self.kind = kind
        self.unit = unit
        self.lemma = lemma
        self.meaning = meaning
        self.meanings = meanings
        self.sentenceTranslation = sentenceTranslation
        self.inTranslation = inTranslation
        self.verbs = verbs
        self.pattern = pattern
        self.parts = parts
        self.warning = warning
        self.level = level
        self.savedSense = savedSense
    }
}

extension LookupCard {
    /// Dónde está la unidad dentro de la traducción. `nil` si el trozo que dio
    /// Claude no aparece: pudo elegir mal la acepción y resaltar algo mentiría.
    public var translationHighlight: Range<String.Index>? {
        let fragment = inTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !fragment.isEmpty else { return nil }
        return sentenceTranslation.range(of: fragment, options: [.caseInsensitive, .diacriticInsensitive])
    }

    /// La guardada que Claude reconoció, entre las que se le mandaron.
    public func matchedSense(in query: LookupQuery) -> SavedSense? {
        query.savedSenses.indices.contains(savedSense) ? query.savedSenses[savedSense] : nil
    }
}

public protocol SelectionExplainer: Sendable {
    func explainSelection(_ query: LookupQuery) async throws -> LookupCard
}
