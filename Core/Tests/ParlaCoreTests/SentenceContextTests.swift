import Testing
import Foundation
@testable import ParlaCore

private func range(of part: String, in text: String) throws -> Range<String.Index> {
    try #require(text.range(of: part))
}

@Test func laOracionQueContieneLaSeleccion() throws {
    let text = "We got your email. We will get back to you soon. Thanks!"
    #expect(SentenceContext.sentence(in: text, around: try range(of: "get back", in: text))
            == "We will get back to you soon.")
}

@Test func sinMasTextoQueLaSeleccionNoHayContexto() throws {
    let text = "went"
    #expect(SentenceContext.sentence(in: text, around: try range(of: "went", in: text)) == nil)
}

@Test func unaOracionLargaSeRecortaAlrededorDeLaSeleccion() throws {
    // Un terminal no pone puntos: 900 letras de palabras de cuatro y un hueco.
    let filler = Array(repeating: "word", count: 90).joined(separator: " ")
    let text = filler + " the deadline slipped " + filler
    let sentence = try #require(SentenceContext.sentence(
        in: text, around: try range(of: "deadline", in: text)))
    #expect(sentence.count <= SentenceContext.maxLength)
    #expect(sentence.contains("the deadline slipped"))
    // Ni empieza ni acaba a mitad de palabra: todo son palabras enteras.
    #expect(sentence.split(separator: " ").allSatisfy {
        ["word", "the", "deadline", "slipped"].contains(String($0))
    })
}
