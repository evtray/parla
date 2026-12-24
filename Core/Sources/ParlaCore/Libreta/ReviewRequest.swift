import Foundation

/// Las reglas que Claude sigue al revisar una nota.
public enum ReviewSystemPrompt {
    public static let text = """
    Revisas un mensaje en español escrito por un hablante nativo de Guatemala para un chat o un correo. \
    Él quiere aprender a escribir mejor, no solo que le corrijan. Busca deslices de teclado, palabras que \
    faltan o sobran, faltas de ortografía, puntuación y redacción.

    Puede llegar un <contexto> antes del <texto>: a quién va el mensaje, el tono o lo que él quiere decir.     Úsalo para entender la intención y corregir según ella, pero corrige solo lo que está dentro de <texto>:     el fragmento siempre sale de ahí. Si el contexto pide un tono formal (un cliente, el trabajo, una     autoridad, alguien a quien trata de usted), lo demasiado informal sí es error: categoria redaccion,     tema registro, con una pista como «muy informal para un cliente». Sin contexto, o con uno informal,     el registro no se marca.

    Qué no es error:
    - El registro informal, el voseo («vos tenés», «mandame», «decime»), los modismos guatemaltecos \
    («chilero», «cabal», «pisto», «patojo»), las abreviaturas deliberadas («xq», «q», «ok»), las risas \
    («jaja»), las palabras en inglés y los nombres propios. Salvo con un contexto formal (arriba).
    - Los marcadores con la forma ⟦n⟧: son datos tapados. Déjalos igual en el fragmento y en la corrección.
    Una falta de ortografía sí es error, aunque sea un chat. No reescribas su estilo: corrige solo lo necesario.

    Cada error:
    - fragmento: copia EXACTA de un trozo del texto, con al menos una palabra entera. Para la puntuación o \
    una palabra que falta, incluye las palabras de alrededor (fragmento «Hola Juan», corrección «Hola, Juan»).
    - ocurrencia: qué aparición de ese fragmento en el texto es, contando desde 1.
    - correccion: el fragmento corregido.
    - pista: qué tipo de error es, en pocas palabras, para que él lo encuentre solo. NUNCA contiene la \
    corrección ni la palabra corregida. Ejemplos: «falta una tilde», «sobra una palabra», «aquí van dos frases», \
    «falta una coma».
    - categoria: desliz, ortografia, puntuacion o redaccion.
    - tema: el del catálogo que mejor le corresponda; otro si ninguno.
    - porque: la regla en una o dos frases, en español sencillo, sin tecnicismos innecesarios.

    Si no hay errores, devuelve errores vacío.
    """
}

public struct ReviewRequestBuilder: Sendable {
    /// El id del modelo, p. ej. `claude-opus-5-5` (`ClaudeModel.rawValue` en la app).
    public let model: String
    public let maxTokens: Int

    public init(model: String, maxTokens: Int = 8000) {
        self.model = model
        self.maxTokens = maxTokens
    }

    /// Haiku no tiene fallback de servidor: rechaza `fallbacks` y su cabecera.
    public var supportsServerFallback: Bool { !model.hasPrefix("claude-haiku") }

    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    /// Sin `minItems`/`maxItems`: la salida estructurada no los admite.
    static var schema: [String: Any] {
        let error: [String: Any] = [
            "type": "object",
            "properties": [
                "fragmento": ["type": "string"],
                "ocurrencia": ["type": "integer"],
                "correccion": ["type": "string"],
                "pista": ["type": "string"],
                "categoria": ["type": "string", "enum": ErrorCategory.allCases.map(\.rawValue)],
                "tema": ["type": "string", "enum": Topic.allCases.map(\.rawValue)],
                "porque": ["type": "string"],
            ],
            "required": ["fragmento", "ocurrencia", "correccion", "pista", "categoria", "tema", "porque"],
            "additionalProperties": false,
        ]
        return [
            "type": "object",
            "properties": ["errores": ["type": "array", "items": error]],
            "required": ["errores"],
            "additionalProperties": false,
        ]
    }

    /// Sin contexto, el texto tal cual; con él, cada uno en su etiqueta.
    static func content(text: String, context: String) -> String {
        let context = context.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !context.isEmpty else { return text }
        return "<contexto>\n\(context)\n</contexto>\n<texto>\n\(text)\n</texto>"
    }

    /// Sin `stream`: la libreta muestra el resultado entero, no a trozos.
    public func makeRequest(text: String, context: String = "", apiKey: String) throws -> URLRequest {
        guard !apiKey.isEmpty else { throw ReviewError.missingAPIKey }
        var payload: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "output_config": [
                "effort": "low",
                "format": ["type": "json_schema", "schema": Self.schema],
            ],
            "system": [[
                "type": "text",
                "text": ReviewSystemPrompt.text,
                "cache_control": ["type": "ephemeral"],
            ]],
            "messages": [["role": "user", "content": Self.content(text: text, context: context)]],
        ]
        if supportsServerFallback { payload["fallbacks"] = "default" }

        var request = URLRequest(url: Self.endpoint, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        if supportsServerFallback {
            request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        }
        // Claves ordenadas: el esquema entra en el prefijo cacheado y un orden al
        // azar estrenaría caché en cada petición.
        request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        return request
    }
}
