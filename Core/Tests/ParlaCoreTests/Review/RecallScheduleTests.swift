import Foundation
import Testing
@testable import ParlaCore

private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Guatemala")!
    return calendar
}

private func date(_ day: Int, hour: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 1, day: day, hour: hour))!
}

/// Siempre el mismo número: 1 da el extremo de abajo y `.max`, el de arriba.
/// Con 0, `Int.random` lo descarta y pide otro sin fin.
private struct Fixed: RandomNumberGenerator {
    let value: UInt64
    mutating func next() -> UInt64 { value }
}

@Test func recordadaPasaAlPlazoSiguiente() {
    var days = 0
    var seen: [Int] = []
    for _ in 0..<7 {
        days = RecallSchedule.interval(after: days, grade: .known)
        seen.append(days)
    }
    #expect(seen == [3, 7, 16, 35, 75, 150, 150])
}

@Test(arguments: [(0, 2), (1, 2), (3, 5), (7, 11), (16, 25), (150, 150)])
func laQueCostoCreceLaMitad(_ before: Int, _ after: Int) {
    #expect(RecallSchedule.interval(after: before, grade: .hard) == after)
}

@Test(arguments: [(0, 1), (1, 1), (3, 1), (7, 3), (35, 17)])
func laOlvidadaVuelveALaMitad(_ before: Int, _ after: Int) {
    #expect(RecallSchedule.interval(after: before, grade: .forgotten) == after)
}

/// De un plazo que no es de la escala (tras costar) también se avanza.
@Test func desdeUnPlazoIntermedioPasaAlSiguienteDeLaEscala() {
    #expect(RecallSchedule.interval(after: 5, grade: .known) == 7)
    #expect(RecallSchedule.interval(after: 17, grade: .known) == 35)
}

/// Repasar de noche no la retrasa: cuenta el día, no la hora.
@Test func tocaDesdeQueEmpiezaElDia() {
    var generator = SystemRandomNumberGenerator()
    #expect(RecallSchedule.due(in: 1, from: date(5, hour: 23), calendar: calendar, using: &generator) == date(6))
    #expect(RecallSchedule.due(in: 3, from: date(5, hour: 8), calendar: calendar, using: &generator) == date(8))
}

/// Las guardadas el mismo día no vuelven siempre juntas.
@Test func losPlazosLargosVarianUnPoco() {
    var low = Fixed(value: 1), high = Fixed(value: .max)
    #expect(RecallSchedule.due(in: 16, from: date(1), calendar: calendar, using: &low) == date(15))
    #expect(RecallSchedule.due(in: 16, from: date(1), calendar: calendar, using: &high) == date(19))
}
