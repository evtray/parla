import SwiftUI
import ParlaCore

/// La vista intercalada de una captura: cada oración del original con su
/// traducción justo debajo, dentro de la forma del original (títulos, ítems
/// con su viñeta y su sangría, tablas).
struct InterlinearView: View {
    let blocks: [InterlinearBlock]
    let sourceIsEnglish: Bool
    let resultIsEnglish: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func view(for block: InterlinearBlock) -> some View {
        switch block {
        case .paragraph(let pairs):
            pairList(pairs, bold: false)
        case .heading(_, let pairs):
            pairList(pairs, bold: true)
        case .listItem(let ordered, let number, let depth, let pairs):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ordered ? "\(number ?? 1)." : "•")
                    .font(sourceFont)
                    .monospacedDigit()
                pairList(pairs, bold: false)
            }
            .padding(.leading, CGFloat(depth) * 14)
        case .table(let header, let rows):
            table(header: header, rows: rows)
        }
    }

    private func pairList(_ pairs: [InterlinearPair], bold: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(pairs.enumerated()), id: \.offset) { _, pair in
                pairView(pair, bold: bold, fixedWidth: false)
            }
        }
    }

    /// El original arriba, en primer plano; la traducción debajo, en el color
    /// de acento, que en Bloques marca el resultado.
    private func pairView(_ pair: InterlinearPair, bold: Bool, fixedWidth: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(MarkdownBlocks.attributed(pair.source))
                .font(bold ? sourceFont.bold() : sourceFont)
                .foregroundStyle(.primary)
            Text(MarkdownBlocks.attributed(pair.result))
                .font(bold ? resultFont.bold() : resultFont)
                .foregroundStyle(Theme.accent)
        }
        .fixedSize(horizontal: fixedWidth, vertical: true)
    }

    /// Como en Bloques: una tabla ancha se desplaza en horizontal.
    private func table(header: [InterlinearPair], rows: [[InterlinearPair]]) -> some View {
        ScrollView(.horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                        pairView(cell, bold: true, fixedWidth: true)
                    }
                }
                Divider()
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            pairView(cell, bold: false, fixedWidth: true)
                        }
                    }
                }
            }
        }
    }

    private var sourceFont: Font { sourceIsEnglish ? Theme.english(.body) : .body }
    private var resultFont: Font { resultIsEnglish ? Theme.english(.callout) : .callout }
}
