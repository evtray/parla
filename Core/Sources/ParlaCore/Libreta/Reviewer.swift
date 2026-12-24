import Foundation

public protocol HTTPClient: Sendable {
    /// El cuerpo y el código de estado.
    func send(_ request: URLRequest) async throws -> (Data, Int)
}

public struct URLSessionClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: URLRequest) async throws -> (Data, Int) {
        let (data, response) = try await session.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

/// Manda una nota (ya tapada) a Claude y devuelve sus errores.
public struct Reviewer: Sendable {
    private let client: any HTTPClient
    private let builder: ReviewRequestBuilder
    private let apiKey: String

    public init(client: any HTTPClient = URLSessionClient(), model: String, apiKey: String) {
        self.client = client
        self.builder = ReviewRequestBuilder(model: model)
        self.apiKey = apiKey
    }

    private struct Envelope: Decodable {
        struct Block: Decodable {
            let type: String
            let text: String?
        }
        let content: [Block]
        let stop_reason: String?
    }

    /// `text` y `context` ya van tapados.
    public func review(_ text: String, context: String = "") async throws -> [ReviewedError] {
        let request = try builder.makeRequest(text: text, context: context, apiKey: apiKey)
        let data: Data
        let status: Int
        do {
            (data, status) = try await client.send(request)
        } catch {
            throw ReviewError.network(error.localizedDescription)
        }

        switch status {
        case 200: break
        case 429: throw ReviewError.rateLimited
        default: throw ReviewError.server(status: status, message: Self.apiMessage(from: data))
        }

        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else {
            throw ReviewError.malformedResponse
        }
        if envelope.stop_reason == "refusal" { throw ReviewError.refused }
        if envelope.stop_reason == "max_tokens" { throw ReviewError.malformedResponse }

        let json = envelope.content.filter { $0.type == "text" }.compactMap(\.text).joined()
        guard let response = try? JSONDecoder().decode(ReviewResponse.self, from: Data(json.utf8)) else {
            throw ReviewError.malformedResponse
        }
        return response.errores
    }

    /// `error.message` del JSON de error de la API; sin él, el cuerpo tal cual.
    private static func apiMessage(from data: Data) -> String? {
        if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = root["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        let body = String(data: data, encoding: .utf8) ?? ""
        return body.isEmpty ? nil : body
    }
}
