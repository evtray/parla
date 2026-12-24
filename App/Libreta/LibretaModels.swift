import Foundation
import SwiftData

// Los datos de la libreta. Listos para CloudKit, como los de `feat/sync-icloud`:
// todo con valor por defecto y nada único (CloudKit no admite `.unique`). El
// error apunta a su nota por `noteID`, sin relación.

/// Una nota de la libreta. El texto completo se borra a los 30 días
/// (`text = nil`); el recuento y sus errores se quedan.
@Model
final class NoteRecord {
    var id: UUID = UUID()
    var createdAt: Date = Date.distantPast
    var updatedAt: Date = Date.distantPast
    var text: String?
    var words: Int = 0
    var reviews: Int = 0
    var copied: Bool = false
    /// Lo que Edwin le contó a Claude (a quién va, qué quiere decir). Se borra con el texto.
    var context: String = ""

    init(id: UUID, createdAt: Date, updatedAt: Date, text: String?, words: Int, reviews: Int, copied: Bool) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.text = text
        self.words = words
        self.reviews = reviews
        self.copied = copied
    }
}

/// Un error de una nota. Se guarda para siempre con su frase: es lo que
/// enseñará (temas, práctica y progreso, más adelante).
@Model
final class ErrorRecord {
    var id: UUID = UUID()
    var noteID: UUID = UUID()
    var fragmento: String = ""
    var correccion: String = ""
    var pista: String = ""
    var porque: String = ""
    var sentence: String = ""
    var categoria: String = ""
    var tema: String = ""
    var state: String = ""
    var at: Date = Date.distantPast

    init(id: UUID, noteID: UUID, fragmento: String, correccion: String, pista: String, porque: String,
         sentence: String, categoria: String, tema: String, state: String, at: Date) {
        self.id = id
        self.noteID = noteID
        self.fragmento = fragmento
        self.correccion = correccion
        self.pista = pista
        self.porque = porque
        self.sentence = sentence
        self.categoria = categoria
        self.tema = tema
        self.state = state
        self.at = at
    }
}

/// Palabra del diccionario personal: no es error. En minúsculas; que no se
/// repita lo cuida `NoteStore`.
@Model
final class DictionaryWord {
    var word: String = ""
    var addedAt: Date = Date.distantPast

    init(word: String, addedAt: Date) {
        self.word = word
        self.addedAt = addedAt
    }
}
