import Foundation
import ParlaCore
import SwiftData

/// Un intento de recordar algo de «Para estudiar». Se guardan todos: con ellos
/// se podrán ajustar los plazos a lo que de verdad se olvida.
///
/// Como `StudyItem`, sin nada único y con valores por defecto, por CloudKit.
@Model
final class StudyReview {
    var reviewedAt: Date = Date.now
    /// «recall»: del inglés al significado.
    var direction: String = "recall"
    /// Un `ReviewGrade`.
    var grade: String = ""
    /// Lo que se tardó en pedir la respuesta.
    var seconds: Double = 0
    var intervalBefore: Int = 0
    var intervalAfter: Int = 0
    /// Otra vez en el mismo repaso, tras olvidarla: no cambia el plazo.
    var isRepeat: Bool = false
    var item: StudyItem?

    init(reviewedAt: Date, grade: ReviewGrade, seconds: Double, intervalBefore: Int, intervalAfter: Int,
         isRepeat: Bool) {
        self.reviewedAt = reviewedAt
        self.grade = grade.rawValue
        self.seconds = seconds
        self.intervalBefore = intervalBefore
        self.intervalAfter = intervalAfter
        self.isRepeat = isRepeat
    }
}

/// Una pregunta del repaso, suelta de la base para poder cruzar de hilo.
struct ReviewPrompt: Equatable, Identifiable, Sendable {
    let id: UUID
    let unit: String
    let meaning: String
    /// `nil` si se guardó sin contexto, o si lo guardado es una oración.
    let sentence: String?
    let translation: String
    let warning: String
}

extension StudyStore {
    /// Lo que falta por repasar hoy, mezclado: dos palabras de la misma oración
    /// seguidas se darían pistas.
    func reviewPrompts(now: Date, calendar: Calendar) -> [ReviewPrompt] {
        let items = allItems()
        let today = calendar.startOfDay(for: now)
        let reviews = (try? modelContext.fetch(FetchDescriptor<StudyReview>(
            predicate: #Predicate { $0.reviewedAt >= today }))) ?? []
        let reviewed = Set(reviews.compactMap { $0.item?.id })
        let introduced = Set(reviews.filter { $0.intervalBefore == 0 }.compactMap { $0.item?.id })
        let ids = Set(ReviewPlan.today(items.map {
            ReviewCandidate(id: $0.id, lemma: StudyText.normal($0.lemma), meaning: StudyText.normal($0.meaning),
                            savedAt: $0.createdAt, dueAt: $0.recallDueAt,
                            reviewedToday: reviewed.contains($0.id), introducedToday: introduced.contains($0.id))
        }, now: now, calendar: calendar))
        return items.filter { ids.contains($0.id) }.map { item in
            let example = item.sortedExamples.first
            return ReviewPrompt(id: item.id, unit: item.unit, meaning: item.meaning, sentence: example?.sentence,
                                translation: example?.translation ?? "", warning: item.warning)
        }.shuffled()
    }

    /// Apunta el repaso y programa el siguiente. Lo que ya no existe (se borró
    /// en Estudio) no es un error: no hay nada que programar.
    func recordReview(of id: UUID, grade: ReviewGrade, seconds: Double, isRepeat: Bool,
                      now: Date, calendar: Calendar) throws {
        guard let item = item(id) else { return }
        let before = item.recallInterval
        if !isRepeat {
            var generator = SystemRandomNumberGenerator()
            item.recallInterval = RecallSchedule.interval(after: before, grade: grade)
            item.recallDueAt = RecallSchedule.due(in: item.recallInterval, from: now, calendar: calendar,
                                                  using: &generator)
        }
        let review = StudyReview(reviewedAt: now, grade: grade, seconds: seconds, intervalBefore: before,
                                 intervalAfter: item.recallInterval, isRepeat: isRepeat)
        modelContext.insert(review)
        review.item = item
        try commit()
    }
}
