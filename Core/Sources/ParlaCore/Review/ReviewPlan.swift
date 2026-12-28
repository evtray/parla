import Foundation

/// Lo que hace falta saber de algo guardado para decidir si toca hoy.
public struct ReviewCandidate: Sendable {
    public let id: UUID
    /// La forma base y la glosa, ya normalizadas: se comparan tal cual.
    public let lemma: String
    public let meaning: String
    public let savedAt: Date
    /// `nil` si nunca se repasó.
    public let dueAt: Date?
    public let reviewedToday: Bool
    /// Hoy fue su primer repaso.
    public let introducedToday: Bool

    public init(id: UUID, lemma: String, meaning: String, savedAt: Date, dueAt: Date?,
                reviewedToday: Bool, introducedToday: Bool) {
        self.id = id
        self.lemma = lemma
        self.meaning = meaning
        self.savedAt = savedAt
        self.dueAt = dueAt
        self.reviewedToday = reviewedToday
        self.introducedToday = introducedToday
    }
}

/// Qué se repasa hoy.
public enum ReviewPlan {
    /// Unos cinco minutos. Lo que no cabe espera a mañana.
    public static let dailyLimit = 30
    /// Cada nueva son varios repasos más adelante: pocas al día.
    public static let newPerDay = 6

    /// Lo que falta por repasar hoy: primero lo más atrasado y, si con eso se
    /// está al día, algunas nuevas. Lo guardado hoy espera a mañana.
    public static func today(_ candidates: [ReviewCandidate], now: Date, calendar: Calendar) -> [UUID] {
        let today = calendar.startOfDay(for: now)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return [] }
        let done = candidates.filter(\.reviewedToday)
        let left = candidates.filter { !$0.reviewedToday }
        let room = max(dailyLimit - done.count, 0)

        let due = left.filter { $0.dueAt.map { $0 < tomorrow } ?? false }
            .sorted { ($0.dueAt ?? today, $0.savedAt) < ($1.dueAt ?? today, $1.savedAt) }
        let new = due.count > room ? [] : left.filter { $0.dueAt == nil && $0.savedAt < today }
            .sorted { $0.savedAt < $1.savedAt }

        // Dos acepciones de una palabra, o dos palabras con la misma glosa, se
        // confunden si salen el mismo día: la segunda espera.
        var lemmas = Set(done.map(\.lemma)), meanings = Set(done.map(\.meaning))
        func take(_ candidates: [ReviewCandidate], _ limit: Int) -> [UUID] {
            var taken: [UUID] = []
            for candidate in candidates where taken.count < limit {
                guard !lemmas.contains(candidate.lemma), !meanings.contains(candidate.meaning) else { continue }
                lemmas.insert(candidate.lemma)
                meanings.insert(candidate.meaning)
                taken.append(candidate.id)
            }
            return taken
        }
        let dueToday = take(due, room)
        let newRoom = max(newPerDay - candidates.filter(\.introducedToday).count, 0)
        return dueToday + take(new, min(newRoom, room - dueToday.count))
    }
}
