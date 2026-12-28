import Foundation
import ParlaCore
import SwiftData
import Synchronization
import Testing
@testable import Parla

/// Contesta con lo que se le diga y apunta las consultas que recibió.
private final class FakeSelectionExplainer: SelectionExplainer {
    private let results: Mutex<[Result<LookupCard, ExplainerError>]>
    private let received = Mutex<[LookupQuery]>([])

    init(_ results: [Result<LookupCard, ExplainerError>]) { self.results = Mutex(results) }

    var queries: [LookupQuery] { received.withLock { $0 } }

    /// La última respuesta se repite.
    func explainSelection(_ query: LookupQuery) async throws -> LookupCard {
        received.withLock { $0.append(query) }
        return try results.withLock { $0.count > 1 ? $0.removeFirst() : $0[0] }.get()
    }
}

private final class Counter: Sendable {
    private let value = Mutex(0)
    var count: Int { value.withLock { $0 } }
    func add() { value.withLock { $0 += 1 } }
}

private let wentCard = LookupCard(kind: .verb, unit: "went", lemma: "go", meaning: "se fue")

private func reader(_ text: String?, context: String? = "She went home.", trusted: Bool = true,
                    reads: Counter = Counter()) -> SelectionReader {
    SelectionReader(
        isTrusted: { trusted },
        askForTrust: {},
        accessibility: {
            reads.add()
            try? await Task.sleep(for: .milliseconds(30))
            return text.map { SelectedText(text: $0, context: context, appName: "Orca", path: .accessibility) }
        },
        copy: { nil },
        screenContext: { _ in nil })
}

@MainActor
private func makeState(_ explainer: FakeSelectionExplainer,
                       reading: SelectionReader = reader("went"),
                       study: StudyStore? = nil) -> AppState {
    AppState(selectionReader: reading, lookupKey: { "k" }, study: study ?? makeStudy().store,
             makeSelectionExplainer: { _ in explainer })
}

/// Un «Para estudiar» propio: el de la app anfitriona lo comparten los tests.
private func makeStudy() -> (store: StudyStore, container: ModelContainer) {
    let container = try! Persistence.makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))
    return (StudyStore(modelContainer: container), container)
}

private func studied(_ container: ModelContainer) -> [StudyItem] {
    (try? ModelContext(container).fetch(FetchDescriptor<StudyItem>())) ?? []
}

/// Espera a que se cumpla, con un tope de dos segundos.
@MainActor
private func eventually(_ condition: @MainActor () -> Bool) async -> Bool {
    for _ in 0..<200 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}

@MainActor
private func readyLookup(_ card: CardPresentation?) -> LookupCard? {
    if case .readyLookup(let lookup) = card?.state { lookup } else { nil }
}

@MainActor
private func hasFailed(_ card: CardPresentation?) -> Bool {
    if case .failed = card?.state { true } else { false }
}

@Test @MainActor func unaSeleccionLlegaComoTarjetaAbierta() async throws {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let state = makeState(explainer)
    defer { state.hidePanel() }
    state.lookUpSelection()
    #expect(await eventually { readyLookup(state.visibleCards.first) == wentCard })
    #expect(state.visibleCards.first?.isExpanded == true)
    let query = try #require(explainer.queries.first)
    #expect(query.selection == "went")
    #expect(query.context == "She went home.")
    #expect(query.appName == "Orca")
}

@Test @MainActor func sinPermisoAvisaYNoLlamaALaAPI() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let state = makeState(explainer, reading: reader("went", trusted: false))
    defer { state.hidePanel() }
    state.lookUpSelection()
    #expect(await eventually { state.lookupNotice == .noPermission })
    #expect(explainer.queries.isEmpty)
    #expect(state.visibleCards.isEmpty)
}

@Test @MainActor func sinSeleccionAvisa() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let state = makeState(explainer, reading: reader(nil))
    defer { state.hidePanel() }
    state.lookUpSelection()
    #expect(await eventually { state.lookupNotice == .nothingSelected })
    #expect(explainer.queries.isEmpty)
}

@Test(arguments: [("Quedamos mañana a las diez", LookupNotice.spanish),
                  (String(repeating: "word ", count: 200), LookupNotice.tooLong)])
@MainActor func loQueNoSeMandaAvisa(_ text: String, _ notice: LookupNotice) async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let state = makeState(explainer, reading: reader(text))
    defer { state.hidePanel() }
    state.lookUpSelection()
    #expect(await eventually { state.lookupNotice == notice })
    #expect(explainer.queries.isEmpty)
    #expect(state.visibleCards.isEmpty)
}

@Test @MainActor func dosAtajosSeguidosLeenUnaSolaVez() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let reads = Counter()
    let state = makeState(explainer, reading: reader("went", reads: reads))
    defer { state.hidePanel() }
    state.lookUpSelection()
    state.lookUpSelection()
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
    #expect(reads.count == 1)
    #expect(explainer.queries.count == 1)
    // Terminada la primera, el atajo vuelve a leer.
    state.lookUpSelection()
    #expect(await eventually { reads.count == 2 })
}

@Test @MainActor func unFalloDejaReintentar() async throws {
    let explainer = FakeSelectionExplainer([.failure(.malformedResponse), .success(wentCard)])
    let state = makeState(explainer)
    defer { state.hidePanel() }
    state.lookUpSelection()
    #expect(await eventually { hasFailed(state.visibleCards.first) })
    state.retry(try #require(state.visibleCards.first))
    #expect(await eventually { readyLookup(state.visibleCards.first) == wentCard })
    #expect(state.visibleCards.count == 1)
}

@Test @MainActor func lookUpDesdeLaTarjetaNoLeeLaSeleccion() async throws {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let reads = Counter()
    let state = makeState(explainer, reading: reader("otra cosa", reads: reads))
    defer { state.hidePanel() }
    state.lookUp("look into", context: "I'll look into it.", appName: "Orca")
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
    #expect(reads.count == 0)
    #expect(explainer.queries.first?.selection == "look into")
}

@Test @MainActor func unaConsultaBuenaQuitaElAvisoAnterior() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let state = makeState(explainer)
    defer { state.hidePanel() }
    state.lookUp("Quedamos mañana a las diez", context: nil, appName: nil)
    #expect(state.lookupNotice == .spanish)
    state.lookUp("went", context: nil, appName: nil)
    #expect(await eventually { state.lookupNotice == nil && !state.visibleCards.isEmpty })
}

@Test @MainActor func sinClaveNoLeeLaSeleccion() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let reads = Counter()
    let state = AppState(selectionReader: reader("went", reads: reads), lookupKey: { nil },
                         makeSelectionExplainer: { _ in explainer })
    defer { state.hidePanel() }
    state.lookUpSelection()
    try? await Task.sleep(for: .milliseconds(80))
    #expect(state.setupError == ExplainerError.missingAPIKey.readableMessage)
    #expect(reads.count == 0)
}

// MARK: - Guardar

private func went(savedSense: Int) -> LookupCard {
    LookupCard(kind: .verb, unit: "went", lemma: "go", meaning: "marcharse",
               sentenceTranslation: "Se fueron.", savedSense: savedSense)
}

@Test @MainActor func laConsultaMandaLasGuardadasParecidas() async throws {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let study = makeStudy()
    let id = try await study.store.save(wentCard, query: LookupQuery(selection: "went"), meaningIndex: nil)
    let state = makeState(explainer, study: study.store)
    defer { state.hidePanel() }
    state.lookUp("went", context: "They went away.", appName: nil)
    #expect(await eventually { !explainer.queries.isEmpty })
    #expect(explainer.queries.first?.savedSenses == [SavedSense(id: id, lemma: "go", meaning: "se fue")])
}

@Test @MainActor func unSentidoYaGuardadoOfreceAnadirEjemplo() async throws {
    let study = makeStudy()
    _ = try await study.store.save(wentCard, query: LookupQuery(selection: "went", context: "She went home."),
                                   meaningIndex: nil)
    let state = makeState(FakeSelectionExplainer([.success(went(savedSense: 0))]), study: study.store)
    defer { state.hidePanel() }
    state.lookUp("went", context: "They went away.", appName: nil)
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
    let card = try #require(state.visibleCards.first)
    #expect(state.saveState(for: card, meaningIndex: nil) == .alreadySaved)
    state.save(card, meaningIndex: nil)
    #expect(state.saveState(for: card, meaningIndex: nil) == .saved)
    #expect(await eventually { studied(study.container).first?.examples?.count == 2 })
    #expect(studied(study.container).count == 1)
}

@Test @MainActor func unSentidoFueraDeRangoSeGuardaComoNuevo() async throws {
    let study = makeStudy()
    _ = try await study.store.save(wentCard, query: LookupQuery(selection: "went"), meaningIndex: nil)
    let state = makeState(FakeSelectionExplainer([.success(went(savedSense: 7))]), study: study.store)
    defer { state.hidePanel() }
    state.lookUp("went", context: "They went away.", appName: nil)
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
    let card = try #require(state.visibleCards.first)
    #expect(state.saveState(for: card, meaningIndex: nil) == .notSaved)
    state.save(card, meaningIndex: nil)
    #expect(await eventually { studied(study.container).count == 2 })
}

@Test @MainActor func guardarDosVecesNoDuplica() async throws {
    let study = makeStudy()
    let state = makeState(FakeSelectionExplainer([.success(wentCard)]), study: study.store)
    defer { state.hidePanel() }
    state.lookUp("went", context: "She went home.", appName: nil)
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
    let card = try #require(state.visibleCards.first)
    state.save(card, meaningIndex: nil)
    state.save(card, meaningIndex: nil)
    #expect(await eventually { !studied(study.container).isEmpty })
    try await Task.sleep(for: .milliseconds(100))
    #expect(studied(study.container).count == 1)
    #expect(studied(study.container).first?.examples?.count == 1)
}

@Test @MainActor func cadaAcepcionSeGuardaPorSuCuenta() async throws {
    let study = makeStudy()
    let issue = LookupCard(kind: .word, unit: "issue", lemma: "issue", meanings: ["problema", "tema"])
    let state = makeState(FakeSelectionExplainer([.success(issue)]), study: study.store)
    defer { state.hidePanel() }
    state.lookUp("issue", context: nil, appName: nil)
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
    let card = try #require(state.visibleCards.first)
    state.save(card, meaningIndex: 1)
    #expect(state.saveState(for: card, meaningIndex: 1) == .saved)
    #expect(state.saveState(for: card, meaningIndex: 0) == .notSaved)
    #expect(await eventually { studied(study.container).map(\.meaning) == ["tema"] })
}

/// La borró en Estudio con la tarjeta aún abierta: guardar la vuelve a crear.
@Test @MainActor func siLaGuardadaYaNoEstaSeGuardaDeNuevo() async throws {
    let study = makeStudy()
    _ = try await study.store.save(wentCard, query: LookupQuery(selection: "went"), meaningIndex: nil)
    let state = makeState(FakeSelectionExplainer([.success(went(savedSense: 0))]), study: study.store)
    defer { state.hidePanel() }
    state.lookUp("went", context: "They went away.", appName: nil)
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
    let context = ModelContext(study.container)
    context.delete(try #require(try context.fetch(FetchDescriptor<StudyItem>()).first))
    try context.save()
    state.save(try #require(state.visibleCards.first), meaningIndex: nil)
    #expect(await eventually { studied(study.container).map(\.meaning) == ["marcharse"] })
}

/// Al consultar una oración pueden ir como parecidas las palabras que contiene.
@Test @MainActor func unaPalabraGuardadaNoHaceGuardadaASuOracion() async throws {
    let study = makeStudy()
    _ = try await study.store.save(wentCard, query: LookupQuery(selection: "went"), meaningIndex: nil)
    let sentence = LookupCard(kind: .sentence, unit: "They went away.", sentenceTranslation: "Se fueron.",
                              savedSense: 0)
    let state = makeState(FakeSelectionExplainer([.success(sentence)]), study: study.store)
    defer { state.hidePanel() }
    state.lookUp("They went away.", context: nil, appName: nil)
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
    let card = try #require(state.visibleCards.first)
    #expect(state.saveState(for: card, meaningIndex: nil) == .notSaved)
    state.save(card, meaningIndex: nil)
    #expect(await eventually { studied(study.container).count == 2 })
}

/// El aviso de la clave no se queda en el panel cuando ya está puesta.
@Test @MainActor func conLaClavePuestaSeVaElAvisoDeQueFalta() async {
    var key: String?
    let state = AppState(selectionReader: reader("went"), lookupKey: { key }, study: makeStudy().store,
                         makeSelectionExplainer: { _ in FakeSelectionExplainer([.success(wentCard)]) })
    defer { state.hidePanel() }
    state.lookUp("went", context: nil, appName: nil)
    #expect(state.setupError == ExplainerError.missingAPIKey.readableMessage)
    key = "k"
    state.lookUp("went", context: nil, appName: nil)
    #expect(state.setupError == nil)
    #expect(await eventually { readyLookup(state.visibleCards.first) != nil })
}

// MARK: - Debajo de la oración

@MainActor
private func inlineCard(_ inline: InlineLookup) -> CardPresentation? {
    if case .card(let card) = inline.shown?.content { card } else { nil }
}

@MainActor
private func inlineNotice(_ inline: InlineLookup) -> String? {
    if case .notice(let text) = inline.shown?.content { text } else { nil }
}

private let sentencePlace = InlineLookup.Place.pair(block: 0, pair: 1)

@Test @MainActor func elDobleClicEnParlaExplicaDebajoSinTocarElPanel() async throws {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let state = makeState(explainer)
    defer { state.hidePanel() }
    let reading = CardPresentation(capture: Capture(imageData: Data(), mediaType: "image/png", capturedAt: Date()))
    state.present(reading)
    let inline = InlineLookup(state: state)
    inline.lookUp("went", context: "She went home.", at: sentencePlace)
    #expect(await eventually { readyLookup(inlineCard(inline)) == wentCard })
    #expect(inline.shown?.place == sentencePlace)
    #expect(explainer.queries.first?.context == "She went home.")
    // Lo que se está leyendo sigue abierto y solo.
    #expect(state.visibleCards.map(\.id) == [reading.id])
    #expect(reading.isExpanded)
}

@Test @MainActor func laConsultaDeDebajoSeGuarda() async throws {
    let study = makeStudy()
    let state = makeState(FakeSelectionExplainer([.success(wentCard)]), study: study.store)
    let inline = InlineLookup(state: state)
    inline.lookUp("went", context: "She went home.", at: .title)
    #expect(await eventually { readyLookup(inlineCard(inline)) != nil })
    let card = try #require(inlineCard(inline))
    state.save(card, meaningIndex: nil)
    #expect(await eventually { studied(study.container).first?.examples?.count == 1 })
    let example = try #require(studied(study.container).first?.examples?.first)
    #expect(example.sentence == "She went home.")
    #expect(example.appName == "Parla")
}

@Test @MainActor func otraPalabraSustituyeALaAnterior() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let inline = InlineLookup(state: makeState(explainer))
    inline.lookUp("went", context: "She went home.", at: sentencePlace)
    #expect(await eventually { readyLookup(inlineCard(inline)) != nil })
    inline.lookUp("home", context: "She went home.", at: .title)
    #expect(await eventually { inline.shown?.place == .title })
    #expect(inlineCard(inline)?.lookup?.selection == "home")
}

/// Dos dobles clics seguidos: solo se manda y se enseña el último.
@Test @MainActor func soloCuentaElUltimoDobleClic() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let inline = InlineLookup(state: makeState(explainer))
    inline.lookUp("went", context: "She went home.", at: sentencePlace)
    inline.lookUp("home", context: "She went home.", at: sentencePlace)
    #expect(await eventually { readyLookup(inlineCard(inline)) != nil })
    #expect(explainer.queries.map(\.selection) == ["home"])
}

@Test @MainActor func laMismaPalabraOtraVezNoGastaOtraPeticion() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let inline = InlineLookup(state: makeState(explainer))
    inline.lookUp("went", context: "She went home.", at: sentencePlace)
    #expect(await eventually { readyLookup(inlineCard(inline)) != nil })
    inline.lookUp("went", context: "She went home.", at: sentencePlace)
    try? await Task.sleep(for: .milliseconds(80))
    #expect(explainer.queries.count == 1)
}

/// En un párrafo, la misma palabra puede querer decir otra cosa en otra oración.
@Test @MainActor func laMismaPalabraEnOtraOracionEsOtraConsulta() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let inline = InlineLookup(state: makeState(explainer))
    let place = InlineLookup.Place.block(0, ofResult: false)
    inline.lookUp("went", context: "She went home.", at: place)
    #expect(await eventually { readyLookup(inlineCard(inline)) != nil })
    inline.lookUp("went", context: "The milk went bad.", at: place)
    #expect(await eventually { explainer.queries.map(\.context) == ["She went home.", "The milk went bad."] })
}

@Test @MainActor func siFalloElDobleClicVuelveAPedirla() async {
    let explainer = FakeSelectionExplainer([.failure(.malformedResponse), .success(wentCard)])
    let inline = InlineLookup(state: makeState(explainer))
    inline.lookUp("went", context: "She went home.", at: sentencePlace)
    #expect(await eventually { hasFailed(inlineCard(inline)) })
    inline.lookUp("went", context: "She went home.", at: sentencePlace)
    #expect(await eventually { readyLookup(inlineCard(inline)) == wentCard })
}

@Test @MainActor func cerrarQuitaLaConsultaYLaQueVieneDeCamino() async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let inline = InlineLookup(state: makeState(explainer))
    inline.lookUp("went", context: "She went home.", at: sentencePlace)
    #expect(await eventually { inline.shown != nil })
    inline.close()
    #expect(inline.shown == nil)
    inline.lookUp("home", context: "She went home.", at: sentencePlace)
    inline.close()
    try? await Task.sleep(for: .milliseconds(80))
    #expect(inline.shown == nil)
    #expect(explainer.queries.map(\.selection) == ["went"])
}

/// En Estudio el panel no se ve: el motivo sale donde se pulsó.
@Test(arguments: [("Quedamos mañana a las diez", "español"),
                  (String(repeating: "word ", count: 200), "Selecciona menos")])
@MainActor func loQueNoSeMandaLoDiceDebajo(_ text: String, _ reason: String) async {
    let explainer = FakeSelectionExplainer([.success(wentCard)])
    let state = makeState(explainer)
    let inline = InlineLookup(state: state)
    inline.lookUp(text, context: nil, at: sentencePlace)
    #expect(await eventually { inlineNotice(inline)?.contains(reason) == true })
    #expect(state.lookupNotice == nil)
    #expect(explainer.queries.isEmpty)
}

@Test @MainActor func sinClaveLoDiceDebajo() async {
    let state = AppState(selectionReader: reader("went"), lookupKey: { nil }, study: makeStudy().store,
                         makeSelectionExplainer: { _ in FakeSelectionExplainer([.success(wentCard)]) })
    let inline = InlineLookup(state: state)
    inline.lookUp("went", context: nil, at: .title)
    #expect(await eventually { inlineNotice(inline) == ExplainerError.missingAPIKey.readableMessage })
    #expect(state.setupError == nil)
}
