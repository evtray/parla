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
    /// Compartido por todas las capturas del panel: cambiarlo en una las cambia todas.
    @AppStorage(Preferences.captureLayoutKey) private var layout: CaptureLayout = .blocks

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
        .box(radius: ThemeRadius.tarjeta)
    }

    // MARK: - Cabecera

    /// La franja de la izquierda pliega y despliega; los controles van aparte,
    /// fuera del gesto: el selector es un control de AppKit y un toque suyo no
    /// debe plegar la tarjeta.
    private var header: some View {
        HStack(spacing: 8) {
            foldArea
            if presentation.isExpanded, let card = readyCard {
                layoutPicker
                IconButton("speaker.wave.2", help: "Escuchar el inglés", size: 24) {
                    onHear(card)
                }
            }
            IconButton("xmark", help: "Quitar del panel (sigue en el historial)", size: 24,
                       action: onDismiss)
        }
    }

    private var foldArea: some View {
        HStack(spacing: 8) {
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color.theme(.texto3))
                .rotationEffect(.degrees(presentation.isExpanded ? 90 : 0))
                .frame(width: 10)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.theme(.texto2))
                .fixedSize()
            if presentation.isExpanded {
                // Con el selector, un título largo y la hora no caben a 320 pt:
                // la hora es lo que sobra.
                ViewThatFits(in: .horizontal) {
                    time
                    Color.clear.frame(width: 0, height: 0)
                }
                Spacer(minLength: 0)
            } else {
                Text(presentation.foldedPreview)
                    .font(.caption)
                    .foregroundStyle(Color.theme(.texto))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                time
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.18)) { presentation.isExpanded.toggle() }
        }
        .help(presentation.isExpanded ? "Plegar" : "Abrir")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(presentation.isExpanded ? "Pliega la tarjeta" : "Abre la tarjeta")
    }

    /// Bloques | Intercalado, con iconos: con texto no cabe a 320 pt.
    private var layoutPicker: some View {
        Picker("Vista", selection: $layout) {
            ForEach(CaptureLayout.allCases, id: \.self) { option in
                Image(systemName: option.systemImage)
                    .help(option.title)
                    .accessibilityLabel(option.title)
                    .tag(option)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .fixedSize()
        .help("Bloques o intercalado")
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
            .font(.figure(.caption))
            .foregroundStyle(Color.theme(.texto3))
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
                .foregroundStyle(Color.theme(.texto2))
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
        let pairs = layout == .interlinear
            ? Interlinear.pair(source: card.source, result: card.result) : nil
        return VStack(alignment: .leading, spacing: 12) {
            if let pairs {
                InterlinearView(blocks: pairs,
                                sourceIsEnglish: side.sourceIsEnglish,
                                resultIsEnglish: side.resultIsEnglish)
            } else {
                if layout == .interlinear {
                    Text("Esta captura no se puede intercalar: el original y la traducción no tienen la misma forma.")
                        .font(.caption)
                        .foregroundStyle(Color.theme(.texto3))
                        .fixedSize(horizontal: false, vertical: true)
                }
                CaptureBlocksView(source: card.source, result: card.result, kind: card.kind, side: side)
            }

            if card.kind == .correct && card.why.isEmpty {
                Label("Nada que corregir", systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(Color.theme(.bien))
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
                    Text("\(lines.count)")
                        .font(.figure(.caption, weight: .semibold))
                        .foregroundStyle(Color.theme(.texto3))
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.theme(.texto2))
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
                .foregroundStyle(Color.theme(.texto2))
            if error.allowsRetry {
                Button("Reintentar", action: onRetry).buttonStyle(.outline)
            }
        }
    }
}
