import Foundation
import Testing
@testable import ParlaCore

private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Guatemala")!
    return calendar
}

private func date(_ day: Int, hour: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
}

private let now = date(20, hour: 10)

private func candidate(_ name: String, saved: Date = date(1), due: Date? = nil, meaning: String? = nil,
                       reviewedToday: Bool = false, introducedToday: Bool = false) -> ReviewCandidate {
    ReviewCandidate(id: UUID(), lemma: name, meaning: meaning ?? "glosa de \(name)", savedAt: saved, dueAt: due,
                    reviewedToday: reviewedToday, introducedToday: introducedToday)
}

private func many(_ count: Int, _ name: String, due: Date? = nil, reviewedToday: Bool = false,
                  introducedToday: Bool = false) -> [ReviewCandidate] {
    (0..<count).map {
        candidate("\(name)\($0)", saved: date(1).addingTimeInterval(Double($0)), due: due,
                  reviewedToday: reviewedToday, introducedToday: introducedToday)
    }
}

private func plan(_ candidates: [ReviewCandidate]) -> [UUID] {
    ReviewPlan.today(candidates, now: now, calendar: calendar)
}

@Test func tocanLasDeHoyYLasAtrasadasPeroNoLasDeManana() {
    let late = candidate("late", due: date(12)), today = candidate("today", due: date(20))
    let tomorrow = candidate("tomorrow", due: date(21))
    #expect(plan([tomorrow, today, late]) == [late.id, today.id])
}

/// Acaba de verla: preguntarla el mismo día no enseña nada.
@Test func loGuardadoHoyEsperaAManana() {
    let old = candidate("old", saved: date(19, hour: 23)), fresh = candidate("fresh", saved: date(20, hour: 1))
    #expect(plan([fresh, old]) == [old.id])
}

@Test func lasNuevasEntranDePocasEnPocasPorOrdenDeGuardado() {
    let new = many(10, "new")
    #expect(plan(new.reversed()) == new.prefix(ReviewPlan.newPerDay).map(\.id))
}

@Test func lasNuevasDeHoyCuentanAunqueYaSeRepasaran() {
    let done = many(4, "done", due: date(21), reviewedToday: true, introducedToday: true)
    #expect(plan(done + many(10, "new")).count == ReviewPlan.newPerDay - 4)
}

@Test func trasUnaPausaHayTopeYNingunaNueva() {
    let late = many(50, "late", due: date(2))
    let ids = plan(late + many(5, "new"))
    #expect(ids.count == ReviewPlan.dailyLimit)
    #expect(Set(ids).isSubset(of: Set(late.map(\.id))))
}

@Test func elTopeEsDelDiaYNoDeCadaVez() {
    let done = many(28, "done", due: date(23), reviewedToday: true)
    #expect(plan(done + many(10, "late", due: date(2))).count == 2)
    #expect(plan(many(30, "done", due: date(23), reviewedToday: true) + many(3, "new")).isEmpty)
}

/// Dos acepciones de una palabra, o dos palabras con la misma glosa, el mismo
/// día se confunden.
@Test func lasParecidasNoVanElMismoDia() {
    let topic = candidate("issue", due: date(10), meaning: "tema")
    let problem = candidate("issue", due: date(11), meaning: "problema")
    let trouble = candidate("trouble", due: date(12), meaning: "problema"), other = candidate("other", due: date(13))
    #expect(plan([topic, problem, trouble, other]) == [topic.id, trouble.id, other.id])
}

@Test func tampocoSiLaParecidaYaSalioHoy() {
    let done = candidate("issue", due: date(23), meaning: "tema", reviewedToday: true)
    #expect(plan([done, candidate("issue", due: date(11), meaning: "problema")]).isEmpty)
}
