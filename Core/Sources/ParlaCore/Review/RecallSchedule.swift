import Foundation

/// Cómo fue el intento de recordar algo guardado.
public enum ReviewGrade: String, Codable, Sendable, CaseIterable {
    case forgotten, hard, known
}

/// Cuándo vuelve a tocar algo guardado, según cómo fue el repaso.
///
/// Plazos que crecen, sin modelo de memoria: para unos cientos de palabras
/// basta. Cada repaso queda registrado, así que se puede cambiar por uno.
public enum RecallSchedule {
    /// Los días entre repasos. El primero es el que pasa desde que se guarda.
    static let steps = [1, 3, 7, 16, 35, 75, 150]

    /// Los días hasta el siguiente repaso. `current` es 0 si nunca se repasó.
    public static func interval(after current: Int, grade: ReviewGrade) -> Int {
        let current = max(current, steps[0])
        let next = steps.first { $0 > current } ?? current
        return switch grade {
        case .known: next
        case .hard: current + (next - current) / 2
        case .forgotten: max(current / 2, steps[0])
        }
    }

    /// El día que toca, desde que empieza. Desde una semana varía un 10 %, para
    /// que lo guardado el mismo día no vuelva siempre junto.
    public static func due(in days: Int, from now: Date, calendar: Calendar,
                           using generator: inout some RandomNumberGenerator) -> Date {
        let spread = days < 7 ? 0 : Int((Double(days) * 0.1).rounded())
        let days = days + Int.random(in: -spread...spread, using: &generator)
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: days, to: today) ?? today
    }
}
