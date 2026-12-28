import SwiftUI
import ParlaCore

/// Pinta el texto de una tarjeta de captura con la estructura del original:
/// párrafos, títulos, listas y tablas.
struct MarkdownBlocks: View {
    let blocks: [CardBlock]
    let font: Font
    let color: ThemeToken
    /// La consulta de un doble clic; `nil` si el texto no es inglés.
    var lookup: InlineLookup?
    var isResult = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                let place = InlineLookup.Place.block(index, ofResult: isResult)
                view(for: block, onLookUp: lookup?.asking(at: place))
                if let lookup { InlineLookupSlot(lookup: lookup, place: place) }
            }
        }
        .foregroundStyle(Color.theme(color))
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func view(for block: CardBlock, onLookUp: CardText.LookUp?) -> some View {
        switch block {
        case .paragraph(let text):
            inline(text, font, onLookUp)
                .fixedSize(horizontal: false, vertical: true)
        case .heading(_, let text):
            inline(text, font.bold(), onLookUp)
                .fixedSize(horizontal: false, vertical: true)
        case .listItem(let ordered, let number, let depth, let text):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ordered ? "\(number ?? 1)." : "•").monospacedDigit()
                inline(text, font, onLookUp).fixedSize(horizontal: false, vertical: true)
            }
            .font(font)
            .padding(.leading, CGFloat(depth) * 14)
        case .table(let header, let rows):
            table(header: header, rows: rows, onLookUp: onLookUp)
        }
    }

    /// Una tabla ancha no cabe en el panel: se desplaza en horizontal en vez
    /// de cortar las columnas.
    private func table(header: [String], rows: [[String]], onLookUp: CardText.LookUp?) -> some View {
        ScrollView(.horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                        inline(cell, font.weight(.semibold), onLookUp).fixedSize()
                    }
                }
                Divider()
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            inline(cell, font, onLookUp).fixedSize()
                        }
                    }
                }
            }
        }
    }

    private func inline(_ text: String, _ font: Font, _ onLookUp: CardText.LookUp?) -> CardText {
        CardText(text: Self.attributed(text), font: font, color: color, onLookUp: onLookUp)
    }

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
        font: .body, color: .texto)
    .padding()
    .frame(width: 360)
}
