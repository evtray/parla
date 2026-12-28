import Foundation
import ParlaCore
import SwiftData
import Testing
@testable import Parla

private let calendar = Calendar.current
private let now = calendar.date(from: DateComponents(year: 2026, month: 5, day: 20, hour: 10))!

private func day(_ offset: Int) -> Date {
    calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
}

private func makeStore() throws -> (StudyStore, ModelContainer) {
    let container = try Persistence.makeContainer(ModelConfiguration(isStoredInMemoryOnly: true))
    return (StudyStore(modelContainer: container), container)
}

/// Guarda «unit» como si hubiera sido hace unos días.
private func save(_ unit: String, meaning: String, sentence: String? = nil, warning: String = "",
                  daysAgo: Int = 5, in store: StudyStore, _ container: ModelContainer) async throws -> UUID {
    let id = try await store.save(
        LookupCard(kind: .word, unit: unit, lemma: unit, meaning: meaning,
                   sentenceTranslation: sentence == nil ? "" : "Traducción.", warning: warning),
        query: LookupQuery(selection: unit, context: sentence), meaningIndex: nil)
    let context = ModelContext(container)
    try #require(try context.fetch(FetchDescriptor<StudyItem>()).first { $0.id == id }).createdAt = day(-daysAgo)
    try context.save()
    return id
}

private func item(_ id: UUID, in container: ModelContainer) throws -> StudyItem {
    try #require(try ModelContext(container).fetch(FetchDescriptor<StudyItem>()).first { $0.id == id })
}

@Test func loGuardadoSePreguntaConSuOracion() async throws {
    let (store, container) = try makeStore()
    let id = try await save("issue", meaning: "problema", sentence: "We found an issue.", warning: "No es «asunto».",
                            in: store, container)
    let prompts = await store.reviewPrompts(now: now, calendar: calendar)
    #expect(prompts == [ReviewPrompt(id: id, unit: "issue", meaning: "problema", sentence: "We found an issue.",
                                     translation: "Traducción.", warning: "No es «asunto».")])
}

@Test func loGuardadoSinOracionSePreguntaSolo() async throws {
    let (store, container) = try makeStore()
    _ = try await save("issue", meaning: "problema", in: store, container)
    let prompt = try #require(await store.reviewPrompts(now: now, calendar: calendar).first)
    #expect(prompt.sentence == nil)
    #expect(prompt.unit == "issue")
}

@Test func repasarLaProgramaYLoRegistra() async throws {
    let (store, container) = try makeStore()
    let id = try await save("issue", meaning: "problema", in: store, container)
    try await store.recordReview(of: id, grade: .known, seconds: 4.5, isRepeat: false, now: now, calendar: calendar)
    #expect(await store.reviewPrompts(now: now, calendar: calendar).isEmpty)
    #expect(await store.reviewPrompts(now: day(2), calendar: calendar).isEmpty)
    #expect(await store.reviewPrompts(now: day(3), calendar: calendar).map(\.id) == [id])

    let saved = try item(id, in: container)
    #expect(saved.recallInterval == 3)
    #expect(saved.recallDueAt == day(3))
    let review = try #require(saved.reviews?.first)
    #expect(review.grade == "known")
    #expect(review.direction == "recall")
    #expect(review.seconds == 4.5)
    #expect(review.reviewedAt == now)
    #expect(review.intervalBefore == 0)
    #expect(review.intervalAfter == 3)
    #expect(!review.isRepeat)
}

/// La segunda vez del mismo día ya acaba de ver la respuesta: acertar no
/// alarga el plazo.
@Test func repetirlaElMismoDiaSoloSeRegistra() async throws {
    let (store, container) = try makeStore()
    let id = try await save("issue", meaning: "problema", in: store, container)
    try await store.recordReview(of: id, grade: .forgotten, seconds: 9, isRepeat: false, now: now, calendar: calendar)
    try await store.recordReview(of: id, grade: .known, seconds: 2, isRepeat: true, now: now, calendar: calendar)
    let saved = try item(id, in: container)
    #expect(saved.recallInterval == 1)
    #expect(saved.recallDueAt == day(1))
    #expect(saved.reviews?.count == 2)
    #expect(saved.reviews?.filter(\.isRepeat).map(\.grade) == ["known"])
}

@Test func lasNuevasDelDiaNoVuelvenALlenarseAlRepasarlas() async throws {
    let (store, container) = try makeStore()
    for index in 0..<8 {
        _ = try await save("word\(index)", meaning: "glosa \(index)", daysAgo: 20 - index, in: store, container)
    }
    let first = await store.reviewPrompts(now: now, calendar: calendar)
    #expect(first.count == ReviewPlan.newPerDay)
    for prompt in first {
        try await store.recordReview(of: prompt.id, grade: .known, seconds: 1, isRepeat: false,
                                     now: now, calendar: calendar)
    }
    #expect(await store.reviewPrompts(now: now, calendar: calendar).isEmpty)
    #expect(await store.reviewPrompts(now: day(1), calendar: calendar).count == 2)
}

/// Se borró en Estudio con el repaso a medias.
@Test func repasarAlgoBorradoNoFalla() async throws {
    let (store, container) = try makeStore()
    let id = try await save("issue", meaning: "problema", in: store, container)
    let context = ModelContext(container)
    for item in try context.fetch(FetchDescriptor<StudyItem>()) { context.delete(item) }
    try context.save()
    try await store.recordReview(of: id, grade: .known, seconds: 1, isRepeat: false, now: now, calendar: calendar)
    #expect(try ModelContext(container).fetch(FetchDescriptor<StudyReview>()).isEmpty)
}

@Test func borrarloSeLlevaSusRepasos() async throws {
    let (store, container) = try makeStore()
    let id = try await save("issue", meaning: "problema", in: store, container)
    try await store.recordReview(of: id, grade: .known, seconds: 1, isRepeat: false, now: now, calendar: calendar)
    let context = ModelContext(container)
    for item in try context.fetch(FetchDescriptor<StudyItem>()) { context.delete(item) }
    try context.save()
    #expect(try ModelContext(container).fetch(FetchDescriptor<StudyReview>()).isEmpty)
}

/// «Para estudiar» como quedó antes del repaso. Anidado en un `VersionedSchema`
/// para que las entidades se sigan llamando igual.
private enum BeforeReviews: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [StudyItem.self, StudyExample.self] }

    @Model
    final class StudyItem {
        var id: UUID = UUID()
        var unit: String = ""
        var lemma: String = ""
        var kind: String = ""
        var meaning: String = ""
        var level: String = ""
        var warning: String = ""
        var patternFormula: String = ""
        var patternNote: String = ""
        var verbs: [LookupVerb] = []
        var parts: [LookupPart] = []
        var searchForms: [String] = []
        var createdAt: Date = Date.now
        @Relationship(deleteRule: .cascade, inverse: \StudyExample.item)
        var examples: [StudyExample]? = []
        init() {}
    }

    @Model
    final class StudyExample {
        var sentence: String = ""
        var translation: String = ""
        var appName: String = ""
        var addedAt: Date = Date.now
        var item: StudyItem?
        init() {}
    }
}

/// Lo que ya se guardó con la Parla instalada tiene que seguir ahí, y entrar en
/// el repaso.
@Test func loGuardadoAntesDelRepasoSeConservaYSeRepasa() async throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "parla-repaso-\(UUID().uuidString).store")
    defer {
        for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
    }
    let id = UUID()
    let verb = LookupVerb(base: "go", spanish: "ir", tense: "Pasado simple", spanishTense: "fue / iba",
                          forms: ["go", "went"], irregular: true)
    do {
        let before = try ModelContainer(for: Schema(versionedSchema: BeforeReviews.self),
                                        configurations: ModelConfiguration(url: url))
        let context = ModelContext(before)
        let old = BeforeReviews.StudyItem()
        old.id = id
        old.unit = "went"
        old.lemma = "go"
        old.kind = "verb"
        old.meaning = "se fue"
        old.verbs = [verb]
        old.searchForms = ["went", "go"]
        old.createdAt = day(-3)
        context.insert(old)
        let example = BeforeReviews.StudyExample()
        example.sentence = "She went home."
        example.translation = "Se fue a casa."
        context.insert(example)
        example.item = old
        try context.save()
    }

    let current = try Persistence.makeContainer(ModelConfiguration(url: url))
    let saved = try item(id, in: current)
    #expect(saved.unit == "went")
    #expect(saved.verbs == [verb])
    #expect(saved.examples?.first?.sentence == "She went home.")
    #expect(saved.recallInterval == 0)
    #expect(saved.recallDueAt == nil)

    let store = StudyStore(modelContainer: current)
    #expect(await store.reviewPrompts(now: now, calendar: calendar).map(\.id) == [id])
    try await store.recordReview(of: id, grade: .known, seconds: 1, isRepeat: false, now: now, calendar: calendar)
    let reopened = try Persistence.makeContainer(ModelConfiguration(url: url))
    #expect(try item(id, in: reopened).reviews?.count == 1)
}
