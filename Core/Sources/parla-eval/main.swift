import Foundation
import ParlaCore

// Uso:
//   PARLA_API_KEY=… swift run parla-eval <carpeta>    capturas: el caso esperado va
//       al principio del nombre (correct-03-borrador.png).
//   swift run parla-eval ocr <carpeta>                el OCR de la lectura en vivo:
//       cada .png con su .txt al lado. No usa la API.
//   PARLA_API_KEY=… swift run parla-eval live <carpeta>
//       la lectura en vivo con diálogos inventados (por defecto, con Haiku 5.5).
// PARLA_MODEL cambia el modelo (por defecto, el de la app).

/// Guarda las líneas SSE de la última petición. Cuando una tarjeta falla, el
/// stream crudo es lo único que dice por qué: un `error` a mitad de camino, un
/// bloque `fallback`, un JSON cortado.
final class RecordingStreamer: HTTPStreamer, @unchecked Sendable {
    private let inner = URLSessionStreamer()
    private let lock = NSLock()
    private var recorded: [String] = []

    var lines: [String] { lock.withLock { recorded } }

    func reset() { lock.withLock { recorded = [] } }

    func stream(_ request: URLRequest) async throws -> HTTPStreamResponse {
        let response = try await inner.stream(request)
        let lines = AsyncThrowingStream<String, Error> { continuation in
            let task = Task {
                do {
                    for try await line in response.lines {
                        self.lock.withLock { self.recorded.append(line) }
                        continuation.yield(line)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
        return HTTPStreamResponse(statusCode: response.statusCode, lines: lines)
    }

    /// Los tokens leídos de la caché, según `message_start`.
    var cacheReadTokens: Int? {
        for line in lines where line.hasPrefix("data:") && line.contains("message_start") {
            guard let data = line.dropFirst("data:".count).data(using: .utf8),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let message = root["message"] as? [String: Any],
                  let usage = message["usage"] as? [String: Any]
            else { continue }
            return usage["cache_read_input_tokens"] as? Int
        }
        return nil
    }
}

/// La forma de un texto de tarjeta, bloque a bloque: la traducción tiene que
/// tener la misma que el original.
private func outline(_ text: String) -> [String] {
    CardMarkdown.parse(text).map { block in
        switch block {
        case .paragraph: "p"
        case .heading(let level, _): "h\(level)"
        case .listItem(_, _, let depth, _): "li\(depth)"
        case .table(let header, let rows): "table \(header.count)x\(rows.count)"
        }
    }
}

/// Cuántos bloques de texto (párrafo, título, ítem) tienen las mismas
/// oraciones en el original y en el resultado: los que la vista intercalada
/// empareja oración a oración. Con estructuras distintas, ninguno.
private func sentenceMatches(_ source: String, _ result: String) -> (matched: Int, total: Int) {
    func texts(_ text: String) -> [String] {
        CardMarkdown.parse(text).compactMap { block in
            switch block {
            case .paragraph(let text), .heading(_, let text), .listItem(_, _, _, let text): text
            case .table: nil
            }
        }
    }
    let sources = texts(source), results = texts(result)
    guard sources.count == results.count else { return (0, sources.count) }
    let matched = zip(sources, results).filter {
        Interlinear.sentences($0).count == Interlinear.sentences($1).count
    }.count
    return (matched, sources.count)
}

/// La evaluación de capturas de siempre: manda cada imagen a la API.
func evalCaptures(in path: String) async throws {
    guard let apiKey = ProcessInfo.processInfo.environment["PARLA_API_KEY"], !apiKey.isEmpty else {
        print("Falta PARLA_API_KEY.")
        exit(2)
    }
    let model = ProcessInfo.processInfo.environment["PARLA_MODEL"] ?? "claude-opus-5-5"

    let folder = URL(fileURLWithPath: path)
    let files = try FileManager.default
        .contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        .filter { ["png", "jpg", "jpeg"].contains($0.pathExtension.lowercased()) }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }

    // Los streams de las capturas que fallan, para leerlos después.
    let failures = FileManager.default.temporaryDirectory.appending(path: "parla-eval")
    try FileManager.default.createDirectory(at: failures, withIntermediateDirectories: true)

    let streamer = RecordingStreamer()
    let explainer = ClaudeExplainer(streamer: streamer,
                                    builder: ClaudeRequestBuilder(model: model),
                                    apiKey: apiKey)
    print("Modelo: \(model) — \(files.count) capturas\n")

    /// Guarda el stream crudo y devuelve dónde quedó.
    func saveStream(of name: String) -> String {
        let file = failures.appending(path: "\(name).sse")
        try? streamer.lines.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
        return file.path
    }

    var hits = 0
    var apiErrors = 0
    var sentenceTotals = (matched: 0, total: 0)
    for file in files {
        let name = file.lastPathComponent
        let expected = name.split(separator: "-").first.flatMap { CaptureKind(rawValue: String($0)) }
        let mediaType = file.pathExtension.lowercased() == "png" ? "image/png" : "image/jpeg"
        let capture = Capture(imageData: try Data(contentsOf: file),
                              mediaType: mediaType,
                              capturedAt: Date())
        streamer.reset()
        do {
            let card = try await explainer.explainCapture(capture, forcing: nil)
            // Elegir bien el caso no basta: fuera de skip, una tarjeta sin
            // resultado no le sirve a nadie.
            let emptyResult = card.kind != .skip && card.result.isEmpty
            // Y la traducción no puede perder ni inventar estructura.
            let shapes = (outline(card.source), outline(card.result))
            let sameShape = card.kind == .skip || shapes.0 == shapes.1
            let ok = card.kind == expected && !emptyResult && sameShape
            if ok { hits += 1 }
            print("\(ok ? "✓" : "✗") \(name): esperado \(expected?.rawValue ?? "?"), "
                  + "eligió \(card.kind.rawValue)\(emptyResult ? " — result vacío" : "")"
                  + (sameShape ? "" : " — estructura distinta: \(shapes.0) ≠ \(shapes.1)"))
            print("   source: \(card.source)")
            print("   result: \(card.result)")
            for line in card.why { print("   • \(line)") }
            if !card.vocab.isEmpty {
                print("   vocab: " + card.vocab.map { "\($0.term) = \($0.meaning)" }
                    .joined(separator: " | "))
            }
            // La vista intercalada: solo cuenta donde el prompt pide las
            // mismas oraciones.
            if card.kind == .understand || card.kind == .translate {
                let sentences = sentenceMatches(card.source, card.result)
                sentenceTotals.matched += sentences.matched
                sentenceTotals.total += sentences.total
                print("   oraciones: \(sentences.matched)/\(sentences.total) bloques casan")
            }
            print("   caché leída: \(streamer.cacheReadTokens.map(String.init) ?? "?") tokens")
            if !ok { print("   stream: \(saveStream(of: name))") }
        } catch {
            apiErrors += 1
            print("✗ \(name): \(error)")
            print("   stream: \(saveStream(of: name))")
        }
        print("")
    }
    print("Acierto: \(hits)/\(files.count)"
          + (apiErrors > 0 ? " — \(apiErrors) sin respuesta válida de la API" : ""))
    print("Oraciones: \(sentenceTotals.matched)/\(sentenceTotals.total) bloques casan")
}

let arguments = CommandLine.arguments
switch (arguments.count, arguments.dropFirst().first) {
case (3, "ocr"?):
    try await evalOCR(in: arguments[2])
case (3, "live"?):
    guard let apiKey = ProcessInfo.processInfo.environment["PARLA_API_KEY"], !apiKey.isEmpty else {
        print("Falta PARLA_API_KEY.")
        exit(2)
    }
    try await evalLive(in: arguments[2], apiKey: apiKey)
case (2, _):
    try await evalCaptures(in: arguments[1])
default:
    print("uso: parla-eval <carpeta con capturas> | parla-eval ocr|live <carpeta>")
    exit(2)
}
