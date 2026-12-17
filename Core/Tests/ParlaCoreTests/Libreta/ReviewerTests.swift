import Foundation
import Testing
@testable import ParlaCore

struct FakeClient: HTTPClient {
    var data: Data = Data()
    var status = 200
    var failure: String?

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        if let failure { throw URLError(.notConnectedToInternet, userInfo: [NSLocalizedDescriptionKey: failure]) }
        return (data, status)
    }
}

private func reply(_ inner: String, stop: String = "end_turn") -> Data {
    let escaped = String(data: try! JSONSerialization.data(withJSONObject: [inner], options: .fragmentsAllowed),
                         encoding: .utf8)!.dropFirst().dropLast()
    return """
    {"content":[{"type":"text","text":\(escaped)}],"stop_reason":"\(stop)",\
    "usage":{"input_tokens":10,"output_tokens":5,"cache_read_input_tokens":3,"cache_creation_input_tokens":2}}
    """.data(using: .utf8)!
}

private let unError = """
{"errores":[{"fragmento":"tambien","ocurrencia":1,"correccion":"también","pista":"falta una tilde",\
"categoria":"ortografia","tema":"tilde_general","porque":"Es aguda terminada en n."}]}
"""

private func reviewer(_ client: FakeClient) -> Reviewer {
    Reviewer(client: client, model: "claude-opus-5-5", apiKey: "k")
}

@Test func leeErrores() async throws {
    let result = try await reviewer(FakeClient(data: reply(unError))).review("tu tambien")
    #expect(result == [ReviewedError(fragmento: "tambien", ocurrencia: 1, correccion: "también",
                                            pista: "falta una tilde", categoria: .ortografia,
                                            tema: .tilde_general, porque: "Es aguda terminada en n.")])
}

@Test func sinErrores() async throws {
    let result = try await reviewer(FakeClient(data: reply(#"{"errores":[]}"#))).review("hola")
    #expect(result.isEmpty)
}

@Test func rechazo() async {
    await #expect(throws: ReviewError.refused) {
        try await reviewer(FakeClient(data: reply("", stop: "refusal"))).review("x")
    }
}

@Test func cortada() async {
    await #expect(throws: ReviewError.malformedResponse) {
        try await reviewer(FakeClient(data: reply(#"{"errores":[{"#, stop: "max_tokens"))).review("x")
    }
}

@Test func erroresHTTP() async {
    await #expect(throws: ReviewError.rateLimited) {
        try await reviewer(FakeClient(status: 429)).review("x")
    }
    await #expect(throws: ReviewError.server(status: 400, message: "x")) {
        try await reviewer(FakeClient(data: Data(#"{"error":{"message":"x"}}"#.utf8), status: 400)).review("x")
    }
    await #expect(throws: ReviewError.network("sin red")) {
        try await reviewer(FakeClient(failure: "sin red")).review("x")
    }
}
