import Testing
@testable import ParlaCore

@Test func prefiereQuitarUnaLetraOTransponer() {
    #expect(Suggestion.best(for: "quiereo", guesses: ["quieres", "quiero"]) == "quiero")
    #expect(Suggestion.best(for: "aprece", guesses: ["parece", "aparece"]) == "parece")
}

@Test func siNingunaLaPrimeraDelSistema() {
    #expect(Suggestion.best(for: "ber", guesses: ["ver", "bar"]) == "ver")
    #expect(Suggestion.best(for: "x", guesses: []) == nil)
}
