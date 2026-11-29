import SwiftUI
import ParlaCore

struct CaptureCardView: View {
    let presentation: CardPresentation
    let onRetry: () -> Void
    let onReclassify: (CaptureKind) -> Void
    let onHear: (CaptureCard) -> Void

    @State private var sourceExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch presentation.state {
            case .pending:
                header(presentation.forcedKind?.label ?? "📷 Leyendo…")
                CardSkeleton()
            case .readyCapture(let card) where card.kind == .skip:
                Text("📷 No encontré texto en la captura.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            case .readyCapture(let card):
                ready(card)
            case .failed(let error):
                header("📷 Captura")
                failed(error)
            case .ready:
                // Una captura nunca recibe una tarjeta de voz.
                EmptyView()
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func header(_ text: String) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
    }

    private func ready(_ card: CaptureCard) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                header(card.kind.label)
                Spacer()
                Button { onHear(card) } label: {
                    Image(systemName: "speaker.wave.2")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Escuchar el inglés")
                .accessibilityLabel("Escuchar el inglés")
            }

            source(card.source)

            let resultBlocks = CardMarkdown.parse(card.result)
            if CardMarkdown.isPlain(resultBlocks) {
                Text(MarkdownBlocks.attributed(card.result))
                    .font(.title3.weight(.semibold))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                MarkdownBlocks(blocks: resultBlocks, font: .body)
            }

            if card.kind == .correct && card.why.isEmpty {
                Label("Nada que corregir", systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.green)
            } else {
                WhyList(lines: card.why)
            }

            if !card.vocab.isEmpty { VocabChips(vocab: card.vocab) }

            Menu("¿No era eso?") {
                ForEach(CaptureKind.allCases.filter { $0 != .skip && $0 != card.kind },
                        id: \.self) { kind in
                    Button(kind.menuLabel) { onReclassify(kind) }
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .font(.caption)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// El original, en gris. Plegado son tres líneas de texto sin símbolos;
    /// desplegado, con la estructura de la captura.
    @ViewBuilder
    private func source(_ text: String) -> some View {
        let blocks = CardMarkdown.parse(text)
        Group {
            if sourceExpanded && !CardMarkdown.isPlain(blocks) {
                MarkdownBlocks(blocks: blocks, font: .caption)
            } else {
                Text("«\(CardMarkdown.plainText(text))»")
                    .font(.caption)
                    .lineLimit(sourceExpanded ? nil : 3)
            }
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { sourceExpanded.toggle() }
    }

    private func failed(_ error: ExplainerError) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(error == .refused ? "No se pudo leer esta captura." : error.readableMessage)
                .font(.callout)
                .foregroundStyle(.secondary)
            if error.allowsRetry {
                Button("Reintentar", action: onRetry).controlSize(.small)
            }
        }
    }
}
