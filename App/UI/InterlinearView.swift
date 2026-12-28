import SwiftUI
import ParlaCore

/// La vista intercalada de una captura: cada oración del original con su
/// traducción justo debajo, dentro de la forma del original (títulos, ítems
/// con su viñeta y su sangría, tablas).
struct InterlinearView: View {
    let blocks: [InterlinearBlock]
    let sourceIsEnglish: Bool
    let resultIsEnglish: Bool
    let lookup: InlineLookup

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                view(for: block, at: index)
            }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func view(for block: InterlinearBlock, at index: Int) -> some View {
        switch block {
        case .paragraph(let pairs):
            pairList(pairs, of: index, bold: false)
        case .heading(_, let pairs):
            pairList(pairs, of: index, bold: true)
        case .listItem(let ordered, let number, let depth, let pairs):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ordered ? "\(number ?? 1)." : "•")
                    .font(sourceFont)
                    .monospacedDigit()
                    .foregroundStyle(Color.theme(.texto2))
                pairList(pairs, of: index, bold: false)
            }
            .padding(.leading, CGFloat(depth) * 14)
        case .table(let header, let rows):
            // Dentro de la tabla no cabe: la consulta sale debajo de ella.
            VStack(alignment: .leading, spacing: 8) {
                table(header: header, rows: rows, place: .table(index))
                InlineLookupSlot(lookup: lookup, place: .table(index))
            }
        }
    }

    private func pairList(_ pairs: [InterlinearPair], of block: Int, bold: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(pairs.enumerated()), id: \.offset) { index, pair in
                let place = InlineLookup.Place.pair(block: block, pair: index)
                pairView(pair, bold: bold, fixedWidth: false, place: place)
                // En una corrección los dos lados son inglés: el español solo está en la consulta.
                InlineLookupSlot(lookup: lookup, place: place,
                                 translated: sourceIsEnglish == resultIsEnglish ? nil : pair.source)
            }
        }
    }

    /// El original arriba, en gris; la traducción debajo, en el color del
    /// texto y con más peso: es lo que en Bloques marca la barra.
    private func pairView(_ pair: InterlinearPair, bold: Bool, fixedWidth: Bool,
                          place: InlineLookup.Place) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            CardText(text: MarkdownBlocks.attributed(pair.source),
                     font: bold ? sourceFont.bold() : sourceFont, color: .texto2,
                     onLookUp: sourceIsEnglish ? lookup.asking(at: place) : nil)
            CardText(text: MarkdownBlocks.attributed(pair.result),
                     font: bold ? resultFont.bold() : resultFont.weight(.medium), color: .texto,
                     onLookUp: resultIsEnglish ? lookup.asking(at: place) : nil)
        }
        .fixedSize(horizontal: fixedWidth, vertical: true)
    }

    /// Como en Bloques: una tabla ancha se desplaza en horizontal.
    private func table(header: [InterlinearPair], rows: [[InterlinearPair]],
                       place: InlineLookup.Place) -> some View {
        ScrollView(.horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                        pairView(cell, bold: true, fixedWidth: true, place: place)
                    }
                }
                Divider()
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            pairView(cell, bold: false, fixedWidth: true, place: place)
                        }
                    }
                }
            }
        }
    }

    private var sourceFont: Font { sourceIsEnglish ? .system(.body) : .body }
    private var resultFont: Font { resultIsEnglish ? .system(.callout) : .callout }
}

/// Se eligió «Intercalado» y la captura no se deja: va encima de los bloques, en el panel y en el historial.
struct InterlinearUnavailableNote: View {
    var body: some View {
        Text("Esta captura no se puede intercalar: el original y la traducción no tienen la misma forma.")
            .font(.caption)
            .foregroundStyle(Color.theme(.texto3))
            .fixedSize(horizontal: false, vertical: true)
    }
}
