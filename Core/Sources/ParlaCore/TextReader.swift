import CoreGraphics
import Foundation
import Vision

/// Lee el texto de un recuadro con Vision, en el propio equipo: la imagen no
/// sale de la Mac (ni del iPhone, que también tiene Vision).
public enum TextReader {
    public static let minimumConfidence: Float = 0.3

    /// Las líneas de arriba abajo, unidas con un espacio. "" si no hay texto.
    public static func read(_ image: CGImage) async throws -> String {
        try await lines(image).map(\.text).joined(separator: " ")
    }

    /// Las líneas de arriba abajo, cada una con su caja: la consulta las
    /// necesita para saber cuál está cerca del puntero y cuáles van juntas.
    public static func lines(_ image: CGImage) async throws -> [ReadLine] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = [Locale.Language(identifier: "en-US")]
        request.usesLanguageCorrection = true
        let observations = try await request.perform(on: image)
        let lines: [ReadLine] = observations
            .filter { $0.confidence >= minimumConfidence }
            .compactMap { observation in
                guard let text = observation.topCandidates(1).first?.string, !text.isEmpty
                else { return nil }
                return ReadLine(text: text, box: observation.boundingBox.cgRect)
            }
        // Vision mide desde abajo: la línea de más arriba tiene el maxY mayor.
        return lines.sorted { a, b in
            a.box.maxY != b.box.maxY ? a.box.maxY > b.box.maxY : a.box.minX < b.box.minX
        }
    }
}

/// Una línea leída en una imagen. La caja está normalizada (de 0 a 1) y mide
/// desde abajo a la izquierda, como la da Vision.
public struct ReadLine: Sendable, Equatable {
    public let text: String
    public let box: CGRect

    public init(text: String, box: CGRect) {
        self.text = text
        self.box = box
    }
}
