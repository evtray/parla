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

    @ObservationIgnored private var window: PadWindow?

    /// Caché del diccionario personal.
    private(set) var dictionary: Set<String> = []

    /// El modelo que revisa, aparte del de traducir. Se guarda al cambiarlo y
    /// vale para la siguiente revisión.
    var reviewModel: ClaudeModel {
        didSet { preferences.libretaModel = reviewModel }
    }

    /// La ventana está a la vista: la casilla del menú emergente se enciende.
    private(set) var isOpen = false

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
        reviewModel = preferences.libretaModel
        dictionary = store.dictionary()
        pad = PadModel(libreta: self)
        purgeIfDue()
    }

    // MARK: - La ventana

    /// La abre bajo el icono de Parla (si no se ve, donde estuvo) o la trae delante.
    func open() {
        purgeIfDue()
        padWindow.show(anchor: StatusAnchor.current())
    }

    /// La casilla y el atajo: abre o cierra.
    func toggle() {
        if !padWindow.isVisible { purgeIfDue() }
        padWindow.toggle(anchor: StatusAnchor.current())
    }

    func close() {
        window?.hide()
    }

    /// Ajustes o las notas, desde la libreta. La libreta flota: se esconde
    /// para no tapar Estudio (p. ej. el campo de la clave). La nota sigue ahí.
    func showStudio(_ section: StudioSection) {
        close()
        openStudio(section)
    }

    private var padWindow: PadWindow {
        if let window { return window }
        let made = PadWindow(model: pad,
                             openSettings: { [unowned self] in showStudio(.settings) },
                             openHistory: { [unowned self] in showStudio(.libreta) },
                             onVisibilityChange: { [unowned self] in isOpen = $0 })
        window = made
        return made
    }

    // MARK: - Datos

    /// El id del modelo para la petición.
    var model: String { reviewModel.rawValue }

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
