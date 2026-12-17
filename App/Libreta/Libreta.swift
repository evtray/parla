import Foundation
import Observation
import ParlaCore

/// La libreta: escribir en español, que Claude marque los errores con una
/// pista y arreglarlos uno mismo. Reúne la nota abierta, lo guardado y el
/// diccionario; `AppState` la crea y el menú emergente, el atajo y Estudio
/// hablan con ella.
@MainActor @Observable
final class Libreta {
    @ObservationIgnored let store: NoteStore
    @ObservationIgnored let preferences: Preferences
    @ObservationIgnored let apiKey: @MainActor () -> String?
    @ObservationIgnored let client: any HTTPClient
    @ObservationIgnored let lexicon: any Lexicon = SystemLexicon()
    @ObservationIgnored let openStudio: @MainActor (StudioSection) -> Void
    @ObservationIgnored private(set) var pad: PadModel!

    /// Caché del diccionario personal.
    private(set) var dictionary: Set<String> = []

    /// Lo informal que no se marca. Se guarda al cambiarlo.
    var acceptedInformal: [String] {
        didSet { preferences.libretaInformal = acceptedInformal }
    }

    @ObservationIgnored private var lastPurge = Date.distantPast

    init(store: NoteStore = NoteStore(),
         preferences: Preferences = .shared,
         apiKey: @escaping @MainActor () -> String? = { KeychainStore.shared.apiKey },
         client: any HTTPClient = URLSessionClient(),
         openStudio: @escaping @MainActor (StudioSection) -> Void) {
        self.store = store
        self.preferences = preferences
        self.apiKey = apiKey
        self.client = client
        self.openStudio = openStudio
        acceptedInformal = preferences.libretaInformal
        dictionary = store.dictionary()
        pad = PadModel(libreta: self)
        purgeIfDue()
    }

    /// El modelo de Parla, leído en cada revisión: cambiarlo en Ajustes vale
    /// para la siguiente.
    var model: String { preferences.model.rawValue }

    /// Lo que no se marca: el diccionario y lo informal.
    var accepted: Set<String> { dictionary.union(acceptedInformal) }

    func addToDictionary(_ word: String) {
        store.addToDictionary(word)
        dictionary = store.dictionary()
    }

    func removeFromDictionary(_ word: String) {
        store.removeFromDictionary(word)
        dictionary = store.dictionary()
    }

    /// Borra notas, errores y diccionario. Nada más de Parla.
    func deleteAll() {
        pad.newNote()
        store.deleteAll()
        dictionary = []
    }

    /// El texto completo dura 30 días. Se mira al arrancar y al abrir la
    /// libreta, como mucho una vez al día.
    func purgeIfDue(now: Date = .now) {
        guard now.timeIntervalSince(lastPurge) >= 86_400 else { return }
        lastPurge = now
        store.purgeOldText(now: now)
    }
}
