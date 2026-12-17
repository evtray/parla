import Foundation
import Testing
@testable import ParlaCore

private func body(_ request: URLRequest) throws -> [String: Any] {
    let data = try #require(request.httpBody)
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@Test func cuerpoDeLaPeticion() throws {
    let request = try ReviewRequestBuilder(model: "claude-opus-5-5").makeRequest(text: "tu tambien", apiKey: "k")
    let json = try body(request)
    #expect(json["model"] as? String == "claude-opus-5-5")
    #expect((json["stream"] as? Bool ?? false) == false)
    let config = try #require(json["output_config"] as? [String: Any])
    #expect(config["effort"] as? String == "low")
    let format = try #require(config["format"] as? [String: Any])
    #expect(format["type"] as? String == "json_schema")
    let schema = try #require(format["schema"] as? [String: Any])
    let errores = try #require((schema["properties"] as? [String: Any])?["errores"] as? [String: Any])
    let item = try #require((errores["items"] as? [String: Any])?["properties"] as? [String: Any])
    #expect((item["categoria"] as? [String: Any])?["enum"] as? [String] == ErrorCategory.allCases.map(\.rawValue))
    #expect((item["tema"] as? [String: Any])?["enum"] as? [String] == Topic.allCases.map(\.rawValue))
    let system = try #require((json["system"] as? [[String: Any]])?.first)
    #expect((system["cache_control"] as? [String: Any])?["type"] as? String == "ephemeral")
    let message = try #require((json["messages"] as? [[String: Any]])?.first)
    #expect(message["content"] as? String == "tu tambien")
    #expect(request.value(forHTTPHeaderField: "x-api-key") == "k")
    #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
}

@Test func haikuSinFallback() throws {
    let haiku = try ReviewRequestBuilder(model: "claude-haiku-5-5").makeRequest(text: "a", apiKey: "k")
    #expect(try body(haiku)["fallbacks"] == nil)
    #expect(haiku.value(forHTTPHeaderField: "anthropic-beta") == nil)
    let opus = try ReviewRequestBuilder(model: "claude-opus-5-5").makeRequest(text: "a", apiKey: "k")
    #expect(try body(opus)["fallbacks"] as? String == "default")
    #expect(opus.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
}

@Test func sinClaveFalla() {
    #expect(throws: ReviewError.missingAPIKey) {
        try ReviewRequestBuilder(model: "claude-opus-5-5").makeRequest(text: "a", apiKey: "")
    }
}

@Test(arguments: ["claude-opus-5", "claude-fable-5-1", "claude-sonnet-5-5"])
func losDemasModelosLlevanFallback(_ model: String) throws {
    let request = try ReviewRequestBuilder(model: model).makeRequest(text: "a", apiKey: "k")
    let json = try body(request)
    #expect(json["model"] as? String == model)
    #expect(json["fallbacks"] as? String == "default")
    #expect(request.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
}

/// El contexto va aparte del texto: Claude lo usa para entender, pero solo
/// corrige lo que está dentro de <texto>.
@Test func elContextoVaAparteDelTexto() throws {
    let request = try ReviewRequestBuilder(model: "claude-opus-5-5")
        .makeRequest(text: "dale mano", context: "  a un cliente, formal \n", apiKey: "k")
    let message = try #require((try body(request)["messages"] as? [[String: Any]])?.first)
    #expect(message["content"] as? String == "<contexto>\na un cliente, formal\n</contexto>\n<texto>\ndale mano\n</texto>")
}

@Test func sinContextoVaSoloElTexto() throws {
    let request = try ReviewRequestBuilder(model: "claude-opus-5-5").makeRequest(text: "dale mano", context: " \n", apiKey: "k")
    let message = try #require((try body(request)["messages"] as? [[String: Any]])?.first)
    #expect(message["content"] as? String == "dale mano")
}

@Test func elPromptSabeDelContextoYDelRegistro() {
    #expect(ReviewSystemPrompt.text.contains("<contexto>"))
    #expect(ReviewSystemPrompt.text.contains("tema registro"))
}
