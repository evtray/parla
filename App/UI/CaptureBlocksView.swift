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
    let lookup: InlineLookup

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            section("Original") {
                MarkdownBlocks(blocks: CardMarkdown.parse(source),
                               font: side.sourceIsEnglish ? .system(.callout) : .callout, color: .texto2,
                               lookup: side.sourceIsEnglish ? lookup : nil)
            }

            section(kind.resultTitle) {
                resultText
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
            let place = InlineLookup.Place.block(0, ofResult: true)
            VStack(alignment: .leading, spacing: 8) {
                CardText(text: MarkdownBlocks.attributed(result),
                         font: side.resultIsEnglish ? .system(.title3).weight(.semibold)
                                                    : .title3.weight(.semibold),
                         color: .texto, onLookUp: side.resultIsEnglish ? lookup.asking(at: place) : nil)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                InlineLookupSlot(lookup: lookup, place: place)
            }
        } else {
            MarkdownBlocks(blocks: blocks, font: side.resultIsEnglish ? .system(.body) : .body, color: .texto,
                           lookup: side.resultIsEnglish ? lookup : nil, isResult: true)
        }
    }
}
