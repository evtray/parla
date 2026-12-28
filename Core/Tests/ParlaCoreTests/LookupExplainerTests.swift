import Foundation
import Testing
@testable import ParlaCore

private let query = LookupQuery(selection: "went", context: "She went home.")

private let wentJSON = #"{"kind":"verb","unit":"went","lemma":"go","meaning":"fue","meanings":[],"#
    + #""sentenceTranslation":"Ella se fue a casa.","inTranslation":"se fue","#
    + #""verbs":[{"base":"go","spanish":"ir","tense":"Pasado simple","spanishTense":"fue / iba","#
    + #""forms":["go","goes","went","gone","going"],"irregular":true}],"#
    + #""pattern":{"formula":"","note":""},"parts":[],"warning":"","level":"A1","savedSense":-1}"#

private func explainer(_ streamer: any HTTPStreamer, apiKey: String = "k") -> any SelectionExplainer {
    ClaudeExplainer(streamer: streamer, apiKey: apiKey)
}

@Test func devuelveLaTarjetaDeLaConsulta() async throws {
    let card = try await explainer(FakeStreamer(lines: sseLines(forJSON: wentJSON))).explainSelection(query)
    #expect(card.kind == .verb)
    #expect(card.lemma == "go")
}

@Test func laConsultaDistingueElRateLimit() async {
    await #expect(throws: ExplainerError.rateLimited) {
        try await explainer(FakeStreamer(statusCode: 429)).explainSelection(query)
    }
}

@Test func unaConsultaCortadaEsRespuestaMalformada() async {
    let cut = String(wentJSON.prefix(60))
    await #expect(throws: ExplainerError.malformedResponse) {
        try await explainer(FakeStreamer(lines: sseLines(forJSON: cut))).explainSelection(query)
    }
}

@Test func laConsultaExigeClaveAntesDeTocarLaRed() async {
    await #expect(throws: ExplainerError.missingAPIKey) {
        try await explainer(FakeStreamer(lines: []), apiKey: "").explainSelection(query)
    }
}
