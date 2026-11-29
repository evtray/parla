import Foundation

/// Un bloque del texto de una tarjeta de captura.
public enum CardBlock: Sendable, Equatable {
    /// Puede traer Markdown inline (negrita, cursiva, enlaces).
    case paragraph(String)
    /// `level` va de 1 a 6.
    case heading(level: Int, text: String)
    /// `number` es el del original en una lista numerada; `nil` con viñeta.
    case listItem(ordered: Bool, number: Int?, depth: Int, text: String)
    /// Cada fila trae tantas celdas como la cabecera.
    case table(header: [String], rows: [[String]])
}

/// El subconjunto de Markdown con el que el modelo conserva la estructura de
/// una captura: párrafos, títulos, listas y tablas. Lo que no reconoce es
/// texto normal, así que un texto sin Markdown es un solo párrafo, como antes.
public enum CardMarkdown {
    public static func parse(_ text: String) -> [CardBlock] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
        var blocks: [CardBlock] = []
        var paragraph: [String] = []

        func closeParagraph() {
            guard !paragraph.isEmpty else { return }
            blocks.append(.paragraph(paragraph.joined(separator: "\n")))
            paragraph = []
        }

        var index = 0
        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                closeParagraph()
            } else if let match = line.wholeMatch(of: headingPattern) {
                closeParagraph()
                blocks.append(.heading(level: match.1.count,
                                       text: String(match.2).trimmingCharacters(in: .whitespaces)))
            } else if let match = line.wholeMatch(of: listPattern) {
                closeParagraph()
                let marker = String(match.2)
                let number = Int(marker.dropLast())
                blocks.append(.listItem(ordered: number != nil, number: number,
                                        depth: match.1.count / 2,
                                        text: String(match.3).trimmingCharacters(in: .whitespaces)))
            } else if trimmed.hasPrefix("|"), index + 1 < lines.count,
                      lines[index + 1].wholeMatch(of: separatorPattern) != nil {
                closeParagraph()
                let header = cells(of: trimmed)
                var rows: [[String]] = []
                index += 2
                while index < lines.count {
                    let row = lines[index].trimmingCharacters(in: .whitespaces)
                    guard row.hasPrefix("|") else { break }
                    rows.append(fitted(cells(of: row), to: header.count))
                    index += 1
                }
                blocks.append(.table(header: header, rows: rows))
                continue
            } else {
                paragraph.append(line)
            }
            index += 1
        }
        closeParagraph()
        return blocks
    }

    /// El texto sin símbolos, para la voz, el historial y la búsqueda.
    public static func plainText(_ text: String) -> String {
        parse(text).flatMap { block -> [String] in
            switch block {
            case .paragraph(let text), .heading(_, let text), .listItem(_, _, _, let text):
                return [stripInline(text)]
            case .table(let header, let rows):
                return ([header] + rows).map { row in
                    row.filter { !$0.isEmpty }.map(stripInline).joined(separator: ", ")
                }.filter { !$0.isEmpty }
            }
        }.joined(separator: "\n")
    }

    /// `true` si `blocks` es vacío o un único párrafo: la tarjeta lo pinta como hoy.
    public static func isPlain(_ blocks: [CardBlock]) -> Bool {
        switch blocks.first {
        case nil: true
        case .paragraph?: blocks.count == 1
        default: false
        }
    }

    /// Quita el Markdown inline (negrita, cursiva, enlaces, código).
    public static func stripInline(_ text: String) -> String {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace)
        guard let attributed = try? AttributedString(markdown: text, options: options) else {
            return text
        }
        return String(attributed.characters)
    }

    // MARK: - Privado

    nonisolated(unsafe) private static let headingPattern = /(#{1,6})\s+(.+)/
    /// Hasta tres cifras: «2024. Fue un buen año» es una frase, no un ítem.
    nonisolated(unsafe) private static let listPattern = /( *)([-*+]|\d{1,3}[.)])\s+(.+)/
    nonisolated(unsafe) private static let separatorPattern =
        /\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*/

    /// Las celdas de una fila: sin las tuberías de los extremos y con `\|`
    /// convertido en un `|` literal.
    private static func cells(of row: String) -> [String] {
        var body = Substring(row)
        if body.hasPrefix("|") { body = body.dropFirst() }
        if body.hasSuffix("|") && !body.hasSuffix("\\|") { body = body.dropLast() }
        var cells: [String] = []
        var current = ""
        var escaped = false
        for character in body {
            if escaped {
                current.append(character == "|" ? "|" : "\\\(character)")
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "|" {
                cells.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(character)
            }
        }
        if escaped { current.append("\\") }
        cells.append(current.trimmingCharacters(in: .whitespaces))
        return cells
    }

    private static func fitted(_ row: [String], to count: Int) -> [String] {
        row.count >= count
            ? Array(row.prefix(count))
            : row + Array(repeating: "", count: count - row.count)
    }
}
