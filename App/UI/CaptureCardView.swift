import SwiftUI
import ParlaCore

/// La tarjeta de una captura. Abierta enseña el original y el resultado en
/// bloques; plegada es una línea con el caso, el principio del original y la
/// hora, para volver a una captura anterior sin recorrer textos largos.
struct CaptureCardView: View {
    let presentation: CardPresentation
    let onRetry: () -> Void
    let onReclassify: (CaptureKind) -> Void
    let onHear: (CaptureCard) -> Void
    /// ✕: la saca del panel. Sigue en el historial.
    let onDismiss: () -> Void

    @State private var whyExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if presentation.isExpanded {
                content
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, presentation.isExpanded ? 12 : 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelCard()
    }

    // MARK: - Cabecera

    /// Toda la franja pliega y despliega; los botones van aparte.
    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.tertiary)
                .rotationEffect(.degrees(presentation.isExpanded ? 90 : 0))
                .frame(width: 10)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .fixedSize()
            if presentation.isExpanded {
                time
                Spacer(minLength: 8)
                if let card = readyCard {
                    HeaderButton(systemImage: "speaker.wave.2", help: "Escuchar el inglés") {
                        onHear(card)
                    }
                }
            } else {
                Text(presentation.foldedPreview)
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                time
            }
            HeaderButton(systemImage: "xmark", help: "Quitar del panel (sigue en el historial)",
                         action: onDismiss)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.18)) { presentation.isExpanded.toggle() }
        }
        .help(presentation.isExpanded ? "Plegar" : "Abrir")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(presentation.isExpanded ? "Pliega la tarjeta" : "Abre la tarjeta")
    }

    private var title: String {
        switch presentation.state {
        case .pending: presentation.forcedKind?.label ?? "📷 Leyendo…"
        case .readyCapture(let card): card.kind.label
        case .failed, .ready: "📷 Captura"
        }
    }

    private var time: some View {
        Text(presentation.date.formatted(date: .omitted, time: .shortened))
            .font(.caption)
            .foregroundStyle(.tertiary)
            .monospacedDigit()
            .fixedSize()
    }

    /// La tarjeta que se puede escuchar: lista y con texto.
    private var readyCard: CaptureCard? {
        if case .readyCapture(let card) = presentation.state, card.kind != .skip { return card }
        return nil
    }

    // MARK: - Contenido

    @ViewBuilder
    private var content: some View {
        switch presentation.state {
        case .pending:
            CardSkeleton()
        case .readyCapture(let card) where card.kind == .skip:
            Text("No encontré texto en la captura.")
                .font(.callout)
                .foregroundStyle(.secondary)
        case .readyCapture(let card):
            ready(card)
        case .failed(let error):
            failed(error)
        case .ready:
            // Una captura nunca recibe una tarjeta de voz.
            EmptyView()
        }
    }

    private func ready(_ card: CaptureCard) -> some View {
        let side = EnglishSide(origin: "screen", kind: card.kind.rawValue)
        return VStack(alignment: .leading, spacing: 12) {
            section("Original") {
                MarkdownBlocks(blocks: CardMarkdown.parse(card.source),
                               font: side.sourceIsEnglish ? Theme.english(.callout) : .callout)
                    .foregroundStyle(.primary.opacity(0.75))
            }

            section(card.kind.resultTitle) {
                result(card.result, isEnglish: side.resultIsEnglish)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Theme.accent)
                            .frame(width: 2)
                    }
            }

            if card.kind == .correct && card.why.isEmpty {
                Label("Nada que corregir", systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.green)
            } else if !card.why.isEmpty {
                why(card.why)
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

    private func section<Body: View>(_ label: String,
                                     @ViewBuilder body: () -> Body) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(.tertiary)
            body()
        }
    }

    /// Una frase o un párrafo, grande como hasta ahora; con estructura, en
    /// tamaño de lectura.
    @ViewBuilder
    private func result(_ text: String, isEnglish: Bool) -> some View {
        let blocks = CardMarkdown.parse(text)
        if CardMarkdown.isPlain(blocks) {
            Text(MarkdownBlocks.attributed(text))
                .font(isEnglish ? Theme.english(.title3).weight(.semibold)
                                : .title3.weight(.semibold))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            MarkdownBlocks(blocks: blocks, font: isEnglish ? Theme.english(.body) : .body)
        }
    }

    /// Plegado por defecto: abierta, la tarjeta ya enseña los dos textos
    /// completos, y el porqué es lo que más la alarga.
    private func why(_ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.18)) { whyExpanded.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .rotationEffect(.degrees(whyExpanded ? 90 : 0))
                        .frame(width: 10)
                    Text("Por qué se dice así")
                    Text("\(lines.count)").foregroundStyle(.tertiary)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(whyExpanded ? "Abierto" : "Plegado")

            if whyExpanded {
                WhyList(lines: lines).transition(.opacity)
            }
        }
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

/// Un botón de icono de la cabecera de la tarjeta, más discreto que los del
/// panel: hay uno por tarjeta.
private struct HeaderButton: View {
    let systemImage: String
    let help: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 10.5, weight: .semibold))
                .frame(width: 20, height: 20)
                .background(Color.primary.opacity(hovering ? 0.1 : 0),
                            in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}
