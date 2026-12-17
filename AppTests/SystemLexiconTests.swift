import Testing
import ParlaCore
@testable import Parla

/// Con el corrector real de macOS, sin red.
@MainActor @Test func correctorDelSistema() {
    let lexicon = SystemLexicon()
    #expect(lexicon.isKnown("quiero", language: "es"))
    #expect(!lexicon.isKnown("quiereo", language: "es"))
    #expect(lexicon.isKnown("deploy", language: "en"))
    #expect(Suggestion.best(for: "quiereo", guesses: lexicon.guesses("quiereo")) == "quiero")
}

/// Voseo con cambio de raíz e imperativos con pronombre (vistos en la revisión
/// con el corrector real).
@MainActor @Test func voseoReal() {
    let checker = LiveChecker(lexicon: SystemLexicon(), accepted: Set(InformalSeed.words))
    for text in ["vos tenés razón", "vos querés ir", "porfa mandame eso", "decime si podés",
                 "andate ya", "vení mañana", "pasame el dato"] {
        #expect(checker.check(text, skipping: []).isEmpty, "\(text)")
    }
    #expect(checker.check("tambien quiereo ir", skipping: []).map(\.word) == ["tambien", "quiereo"])
}

@MainActor @Test func numerosConLetrasReales() {
    let checker = LiveChecker(lexicon: SystemLexicon(), accepted: Set(InformalSeed.words))
    for text in ["el 2do piso", "te paso Q50", "a las 10am"] {
        #expect(checker.check(text, skipping: []).isEmpty, "\(text)")
    }
    #expect(checker.check("lo que3 pasa", skipping: []).map(\.suggestion) == ["que"])
}
