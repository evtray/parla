import SwiftUI
import ParlaCore

/// Pinta el texto de una tarjeta de captura con la estructura del original:
/// párrafos, títulos, listas y tablas.
struct MarkdownBlocks: View {
    let blocks: [CardBlock]
    let font: Font

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func view(for block: CardBlock) -> some View {
        switch block {
        case .paragraph(let text):
            inline(text)
                .font(font)
                .fixedSize(horizontal: false, vertical: true)
        case .heading(_, let text):
            inline(text)
                .font(font.bold())
                .fixedSize(horizontal: false, vertical: true)
        case .listItem(let ordered, let number, let depth, let text):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ordered ? "\(number ?? 1)." : "•").monospacedDigit()
                inline(text).fixedSize(horizontal: false, vertical: true)
            }
            .font(font)
            .padding(.leading, CGFloat(depth) * 14)
        case .table(let header, let rows):
            table(header: header, rows: rows)
        }
    }

    /// Una tabla ancha no cabe en el panel: se desplaza en horizontal en vez
    /// de cortar las columnas.
    private func table(header: [String], rows: [[String]]) -> some View {
        ScrollView(.horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                        inline(cell).font(font.weight(.semibold)).fixedSize()
                    }
                }
                Divider()
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            inline(cell).font(font).fixedSize()
                        }
                    }
                }
            }
        }
    }

    private func inline(_ text: String) -> Text { Text(Self.attributed(text)) }

    /// El Markdown inline de una línea (negrita, cursiva, enlaces) ya resuelto.
    /// Si no se puede leer, el texto tal cual.
    static func attributed(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}

#Preview {
    MarkdownBlocks(
        blocks: CardMarkdown.parse("""
        # Menú

        Elige **uno**:

        - Café
          - Con leche
        - Té

        | Plan | Almacenamiento | Soporte | Precio | Usuarios | Facturación |
        |---|---|---|---|---|---|
        | Free | 5 GB | Foro | Gratis | 1 | — |
        | Pro | 1 TB | Correo al día siguiente | 12 $ por puesto | 10 | Mensual |
        """),
        font: .body)
    .padding()
    .frame(width: 360)
}
