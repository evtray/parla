import Foundation
import Testing
@testable import ParlaCore

private func body(_ query: LookupQuery) throws -> [String: Any] {
    let request = try ClaudeRequestBuilder().makeLookupRequest(for: query, apiKey: "k")
    let data = try #require(request.httpBody)
    return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

private func schema(_ body: [String: Any]) throws -> [String: Any] {
    let config = try #require(body["output_config"] as? [String: Any])
    let format = try #require(config["format"] as? [String: Any])
    return try #require(format["schema"] as? [String: Any])
}

@Test func laConsultaLlevaSuPropioPrompt() throws {
    let system = try #require(try body(LookupQuery(selection: "went"))["system"] as? [[String: Any]])
    #expect(system.first?["text"] as? String == LookupSystemPrompt.text)
}

/// La salida estructurada exige que todas las claves sean obligatorias: lo que
/// falta llega vacío, no ausente.
@Test func elEsquemaDeLaConsultaExigeTodosLosCamposDeLaTarjeta() throws {
    let schema = try schema(body(LookupQuery(selection: "went")))
    let properties = try #require(schema["properties"] as? [String: Any])
    let required = try #require(schema["required"] as? [String])
    let encoded = try JSONEncoder().encode(LookupCard(kind: .word, unit: "went"))
    let fields = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    #expect(Set(required) == Set(fields.keys))
    #expect(Set(properties.keys) == Set(fields.keys))
    #expect(schema["additionalProperties"] as? Bool == false)
    let kind = try #require(properties["kind"] as? [String: Any])
    #expect(kind["enum"] as? [String] == LookupKind.allCases.map(\.rawValue))
}

/// Lo mismo para los objetos de dentro: verbos, patrón y partes.
@Test func losObjetosDeDentroDelEsquemaCoincidenConSusTipos() throws {
    let properties = try #require(try schema(body(LookupQuery(selection: "went")))["properties"] as? [String: Any])
    func keys(_ value: some Encodable) throws -> Set<String> {
        let data = try JSONEncoder().encode(value)
        return Set(try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any]).keys)
    }
    func check(_ object: [String: Any]?, _ expected: Set<String>) throws {
        let object = try #require(object)
        #expect(Set(try #require(object["required"] as? [String])) == expected)
        #expect(Set(try #require(object["properties"] as? [String: Any]).keys) == expected)
        #expect(object["additionalProperties"] as? Bool == false)
    }
    let verbs = try #require(properties["verbs"] as? [String: Any])
    let parts = try #require(properties["parts"] as? [String: Any])
    try check(verbs["items"] as? [String: Any],
              keys(LookupVerb(base: "", spanish: "", tense: "", spanishTense: "", forms: [], irregular: false)))
    try check(parts["items"] as? [String: Any], keys(LookupPart(english: "", spanish: "")))
    try check(properties["pattern"] as? [String: Any], keys(LookupPattern()))
}

@Test func laConsultaMandaLaSeleccionYSuOracion() {
    let content = ClaudeRequestBuilder.lookupContent(
        LookupQuery(selection: "get back", context: "We will get back to you soon."))
    #expect(content == "Selección: get back\nOración: We will get back to you soon.")
}

@Test func sinOracionLoDice() {
    let content = ClaudeRequestBuilder.lookupContent(LookupQuery(selection: "issue"))
    #expect(content == "Selección: issue\nSin oración: no se ve el contexto.")
}

@Test func lasGuardadasVanNumeradasDesdeCero() {
    let content = ClaudeRequestBuilder.lookupContent(LookupQuery(
        selection: "went", context: "She went home.", savedSenses: [
            SavedSense(id: UUID(), lemma: "go", meaning: "ir"),
            SavedSense(id: UUID(), lemma: "go", meaning: "funcionar"),
        ]))
    #expect(content.hasSuffix("Ya guardadas:\n0. go — ir\n1. go — funcionar"))
}

@Test func sinClaveNoHayPeticion() {
    #expect(throws: ExplainerError.missingAPIKey) {
        try ClaudeRequestBuilder().makeLookupRequest(for: LookupQuery(selection: "went"), apiKey: "")
    }
}

// MARK: - Lo que el prompt tiene que pedir

/// Sin cortes de línea ni sangría: el prompt parte las frases donde le caben.
private let prompt = LookupSystemPrompt.text
    .split(whereSeparator: \.isWhitespace).joined(separator: " ")

@Test(arguments: [
    "la acepción que tiene en esa oración",
    "de una a seis palabras",
    "unit es el bloque entero",
    "nunca más de 40 palabras",
    "nunca más de 25 palabras",
    "el nombre del tiempo en español",
    "base, -s, pasado, participio, -ing",
    "copiado letra por letra de sentenceTranslation",
    "savedSense es el número",
    "hasta tres",
])
func elPromptPide(_ phrase: String) {
    #expect(prompt.contains(phrase))
}
