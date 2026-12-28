import Foundation
import ParlaCore
import SwiftData
import Testing
@testable import Parla

/// Un repaso con su base, sus ajustes y su reloj.
@MainActor
final class ReviewBench {
    let container: ModelContainer
    let store: StudyStore
    let defaultsName = "parla-repaso-\(UUID().uuidString)"
    var now = Calendar.current.date(from: DateComponents(year: 2026, month: 5, day: 20, hour: 10))!

    init(_ units: [String] = []) throws {
        container = try Persistence.makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))
        store = StudyStore(modelContainer: container)
        try add(units)
    }

    deinit { UserDefaults.standard.removePersistentDomain(forName: defaultsName) }

    /// Guardadas la semana anterior, con la oración «Say <unit> now.».
    func add(_ units: [String]) throws {
        let context = ModelContext(container)
        for unit in units {
            let item = StudyItem(card: LookupCard(kind: .word, unit: unit, lemma: unit), meaning: "glosa de \(unit)")
            item.createdAt = now.addingTimeInterval(-7 * 86_400)
            context.insert(item)
            let example = StudyExample(sentence: "Say \(unit) now.", translation: "Di \(unit) ya.", appName: "Orca")
            context.insert(example)
            example.item = item
        }
        try context.save()
    }

    func session() -> ReviewSession {
        ReviewSession(store: store, preferences: Preferences(defaults: UserDefaults(suiteName: defaultsName)!),
                      now: { self.now })
    }

    func opened() async -> ReviewSession {
        let session = session()
        await session.refresh()
        session.open()
        return session
    }

    /// Mira la respuesta y dice cómo fue, sin prisa.
    func answer(_ grade: ReviewGrade, in session: ReviewSession) async {
        now += 3
        session.reveal()
        now += 2
        await session.grade(grade)
    }

    func reviews() throws -> [StudyReview] {
        try ModelContext(container).fetch(FetchDescriptor<StudyReview>(sortBy: [SortDescriptor(\.reviewedAt)]))
    }
}

@Test @MainActor func sinNadaQueRepasarNoSale() async throws {
    let bench = try ReviewBench()
    let session = bench.session()
    await session.refresh()
    #expect(!session.isVisible)
    session.open()
    #expect(!session.isOpen)
}

@Test @MainActor func salePlegadoYNoPreguntaHastaAbrirlo() async throws {
    let bench = try ReviewBench(["one", "two"])
    let session = bench.session()
    await session.refresh()
    #expect(session.isVisible)
    #expect(!session.isOpen)
    #expect(session.remaining == 2)
}

@Test @MainActor func seRecordaAntesDeVerLaRespuesta() async throws {
    let bench = try ReviewBench(["one"])
    let session = await bench.opened()
    #expect(session.current?.unit == "one")
    #expect(!session.showsAnswer)
    // Sin haber visto la respuesta no hay nada que calificar.
    bench.now += 5
    await session.grade(.known)
    #expect(try bench.reviews().isEmpty)
    session.reveal()
    #expect(session.showsAnswer)
}

@Test @MainActor func calificarPasaALaSiguienteYGuardaElTiempo() async throws {
    let bench = try ReviewBench(["one", "two"])
    let session = await bench.opened()
    let first = session.current
    await bench.answer(.known, in: session)
    #expect(session.current != nil)
    #expect(session.current != first)
    #expect(!session.showsAnswer)
    #expect(session.position == 1)
    // Lo que tardó en pedir la respuesta, no en calificarse.
    #expect(try bench.reviews().map(\.seconds) == [3])
}

@Test @MainActor func laOlvidadaVuelveAlFinalHastaRecordarla() async throws {
    let bench = try ReviewBench(["one", "two"])
    let session = await bench.opened()
    let first = try #require(session.current)
    await bench.answer(.forgotten, in: session)
    #expect(session.total == 3)
    await bench.answer(.known, in: session)
    #expect(session.current == first)
    await bench.answer(.forgotten, in: session)
    #expect(session.current == first)
    await bench.answer(.hard, in: session)
    #expect(session.isFinished)
    #expect(session.isVisible)
    #expect(session.reviewedCount == 2)
    #expect(try bench.reviews().map(\.isRepeat) == [false, false, true, true])
}

@Test @MainActor func alTerminarYPlegarDesaparece() async throws {
    let bench = try ReviewBench(["one"])
    let session = await bench.opened()
    await bench.answer(.known, in: session)
    #expect(session.isVisible)
    session.fold()
    #expect(!session.isVisible)
}

/// «Ver respuesta» y los botones de calificar caen en el mismo sitio.
@Test @MainActor func unDobleClicNoCalificaNiDestapaSinQuerer() async throws {
    let bench = try ReviewBench(["one", "two"])
    let session = await bench.opened()
    bench.now += 3
    session.reveal()
    bench.now += 0.1
    await session.grade(.known)
    #expect(try bench.reviews().isEmpty)
    #expect(session.showsAnswer)
    bench.now += 2
    await session.grade(.known)
    #expect(session.position == 1)
    bench.now += 0.1
    session.reveal()
    #expect(!session.showsAnswer)
}

/// Llegó una captura en medio: el repaso se pliega y luego sigue donde iba.
@Test @MainActor func plegarloAMediasNoPierdeElSitio() async throws {
    let bench = try ReviewBench(["one", "two", "three"])
    let session = await bench.opened()
    await bench.answer(.forgotten, in: session)
    let second = session.current
    bench.now += 3
    session.reveal()
    session.fold()
    await session.refresh()
    session.open()
    #expect(session.current == second)
    #expect(session.showsAnswer)
    #expect(session.total == 4)
}

@Test @MainActor func alDiaSiguienteSeVuelveAPreparar() async throws {
    let bench = try ReviewBench(["one", "two"])
    let session = await bench.opened()
    await bench.answer(.known, in: session)
    session.fold()
    bench.now += 86_400
    await session.refresh()
    #expect(session.position == 0)
    #expect(session.total == 1)
}

@Test @MainActor func sinEmpezarSeActualiza() async throws {
    let bench = try ReviewBench(["one"])
    let session = bench.session()
    await session.refresh()
    try bench.add(["two"])
    await session.refresh()
    #expect(session.remaining == 2)
}

@Test @MainActor func quitarloLoEscondePorHoyTambienAlReabrirParla() async throws {
    let bench = try ReviewBench(["one"])
    let session = await bench.opened()
    session.dismissForToday()
    #expect(!session.isVisible)
    let reopened = bench.session()
    await reopened.refresh()
    #expect(!reopened.isVisible)
    // El menú lo sigue ofreciendo.
    #expect(reopened.remaining == 1)
    reopened.open()
    #expect(reopened.isVisible)
    reopened.fold()
    #expect(reopened.isVisible)
}

@Test @MainActor func quitarloSoloValeEseDia() async throws {
    let bench = try ReviewBench(["one"])
    let session = await bench.opened()
    session.dismissForToday()
    bench.now += 86_400
    await session.refresh()
    #expect(session.isVisible)
}
