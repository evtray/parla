import SwiftUI
import ParlaCore

/// La vista «Bloques» de una captura: el original entero y, debajo, el
/// resultado entero, marcado con una barra de 2 pt del color del texto, como
/// la fila elegida. La usa la tarjeta del panel; la usará también el detalle
/// del historial.
struct CaptureBlocksView: View {
    let source: String
    let result: String
    let kind: CaptureKind
    /// En qué lado está el inglés.
    let side: EnglishSide

    init(source: String, result: String, kind: CaptureKind, side: EnglishSide) {
        self.source = source
        self.result = result
        self.kind = kind
        self.side = side
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            section("Original") {
                MarkdownBlocks(blocks: CardMarkdown.parse(source),
                               font: side.sourceIsEnglish ? .system(.callout) : .callout)
                    .foregroundStyle(Color.theme(.texto2))
            }

            section(kind.resultTitle) {
                resultText
                    .foregroundStyle(Color.theme(.texto))
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill(Color.theme(.texto))
                            .frame(width: 2)
                    }
            }
        }
    }

    private func section<Body: View>(_ label: String,
                                     @ViewBuilder body: () -> Body) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            SectionLabel(label)
            body()
        }
    }

    /// Una frase o un párrafo, grande como hasta ahora; con estructura, en
    /// tamaño de lectura.
    @ViewBuilder
    private var resultText: some View {
        let blocks = CardMarkdown.parse(result)
        if CardMarkdown.isPlain(blocks) {
            Text(MarkdownBlocks.attributed(result))
                .font(side.resultIsEnglish ? .system(.title3).weight(.semibold)
                                           : .title3.weight(.semibold))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            MarkdownBlocks(blocks: blocks, font: side.resultIsEnglish ? .system(.body) : .body)
        }
    }
}
