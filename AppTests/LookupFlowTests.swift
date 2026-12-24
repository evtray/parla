import Foundation
import ParlaCore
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
                       reading: SelectionReader = reader("went")) -> AppState {
    AppState(selectionReader: reading, lookupKey: { "k" }, makeSelectionExplainer: { _ in explainer })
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
