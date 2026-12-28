import ParlaCore
import SwiftUI

/// Qué ofrece el botón de guardar.
enum LookupSaveState: Equatable {
    case notSaved
    /// Se guardó desde esta tarjeta, o ya estaba y no hay nada que añadir.
    case saved
    /// La acepción ya estaba: guardar le suma esta oración como otro ejemplo.
    case alreadySaved
}

/// La tarjeta de una consulta: una palabra en su contexto, un verbo con su
/// conjugación, un patrón o una oración entera.
struct LookupCardView: View {
    let presentation: CardPresentation
    /// `nil` es la glosa principal; un número, esa acepción de `meanings`.
    let saveState: (Int?) -> LookupSaveState
    let onSave: (Int?) -> Void
    /// Consulta un trozo de la oración, con la oración como contexto.
    let onLookUp: (String) -> Void
    let onHear: (String) -> Void
    let onRetry: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        FoldingCard(presentation: presentation, title: "📖 Consulta",
                    dismissHelp: "Quitar del panel", onDismiss: onDismiss) {
            if let card = readyCard {
                IconButton("speaker.wave.2", help: "Escuchar en inglés", size: 24) { onHear(card.unit) }
            }
        } content: {
            LookupContent(presentation: presentation, saveState: saveState, onSave: onSave,
                          onLookUp: onLookUp, onRetry: onRetry)
        }
    }

    private var readyCard: LookupCard? { presentation.explainedLookup }
}

extension CardPresentation {
    /// La consulta que explicó algo: se puede escuchar.
    var explainedLookup: LookupCard? {
        if case .readyLookup(let card) = state, card.kind != .skip { return card }
        return nil
    }
}

/// Lo que explica una consulta, igual en la tarjeta del panel y debajo de una
/// oración de Parla.
struct LookupContent: View {
    let presentation: CardPresentation
    let saveState: (Int?) -> LookupSaveState
    let onSave: (Int?) -> Void
    let onLookUp: (String) -> Void
    let onRetry: () -> Void
    /// Lo que la primera línea deja libre a la derecha, para los botones de
    /// quien la enseña debajo de una oración.
    var firstLineInset: CGFloat = 0
    /// Falso si la oración y su traducción ya están justo encima.
    var showsSentence = true

    private var isInline: Bool { firstLineInset > 0 }

    var body: some View {
        switch presentation.state {
        case .pending:
            VStack(alignment: .leading, spacing: 10) {
                Text(presentation.lookup?.selection ?? "")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.theme(.texto))
                    .lineLimit(isInline ? 1 : 3)
                    .padding(.trailing, firstLineInset)
                CardSkeleton()
            }
        case .readyLookup(let card) where card.kind == .skip:
            Text(CardPresentation.nothingToExplain)
                .font(.callout)
                .foregroundStyle(Color.theme(.texto2))
                .padding(.trailing, firstLineInset)
        case .readyLookup(let card) where card.kind == .sentence:
            sentence(card)
        case .readyLookup(let card):
            unit(card)
        case .failed(let error):
            VStack(alignment: .leading, spacing: 8) {
                Text(error.readableMessage)
                    .font(.callout)
                    .foregroundStyle(Color.theme(.texto2))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, firstLineInset)
                if error.allowsRetry {
                    Button("Reintentar", action: onRetry).buttonStyle(.outline)
                }
            }
        case .ready, .readyCapture:
            // Una consulta nunca recibe una tarjeta de voz ni de captura.
            EmptyView()
        }
    }

    // MARK: - Una palabra, un verbo o un patrón

    private func unit(_ card: LookupCard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(card.unit)
                        .font(.title3.weight(.semibold))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    if !card.level.isEmpty {
                        Badge(card.level).help("Nivel aproximado de este significado")
                    }
                }
                .padding(.trailing, firstLineInset)
                if !card.meaning.isEmpty {
                    Text(card.meaning)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let note = LookupCardText.blockNote(unit: card.unit,
                                                       selection: presentation.lookup?.selection ?? "") {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(Color.theme(.texto3))
                }
            }
            .foregroundStyle(Color.theme(.texto))

            if showsSentence { context(card) }
            if card.meaning.isEmpty, !card.meanings.isEmpty { senses(card) }
            grammar(card, unit: card.kind == .verb ? card.unit : nil)
            if !(card.meaning.isEmpty && !card.meanings.isEmpty) { saveButton(nil) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// La oración con la unidad marcada y su traducción con el trozo que le
    /// corresponde.
    @ViewBuilder
    private func context(_ card: LookupCard) -> some View {
        if let query = presentation.lookup, let sentence = query.context {
            VStack(alignment: .leading, spacing: 4) {
                Text(marked(sentence, at: unitRange(card, in: sentence, selection: query.selection)))
                if !card.sentenceTranslation.isEmpty {
                    Text(marked(card.sentenceTranslation, at: card.translationHighlight))
                        .foregroundStyle(Color.theme(.texto2))
                }
            }
            .font(.callout)
            .foregroundStyle(Color.theme(.texto))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// La unidad, o la selección si el bloque va partido («look it up»).
    private func unitRange(_ card: LookupCard, in sentence: String,
                           selection: String) -> Range<String.Index>? {
        ExpressionHighlight.ranges(of: [card.unit], in: sentence).first
            ?? ExpressionHighlight.ranges(of: [selection], in: sentence).first
    }

    /// En seminegrita y subrayado, como en los cuadernos: no solo con color.
    private func marked(_ text: String, at range: Range<String.Index>?) -> AttributedString {
        var result = AttributedString(text)
        if let range, let attributed = Range(range, in: result) {
            result[attributed].underlineStyle = .single
            result[attributed].font = .callout.weight(.semibold)
        }
        return result
    }

    /// Sin contexto no hay una sola glosa: cada acepción se guarda aparte.
    private func senses(_ card: LookupCard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(card.meanings.enumerated()), id: \.offset) { index, meaning in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(meaning)
                        .foregroundStyle(Color.theme(.texto))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    saveButton(index)
                }
            }
            // Debajo de una oración ya se mandó todo lo que había.
            if !isInline {
                Text("Para el significado exacto, selecciona la oración entera.")
                    .font(.caption)
                    .foregroundStyle(Color.theme(.texto3))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Una oración

    private func sentence(_ card: LookupCard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if showsSentence {
                VStack(alignment: .leading, spacing: 6) {
                    FlowLayout(spacing: 4) {
                        ForEach(Array(LookupCardText.words(in: card.unit).enumerated()), id: \.offset) { _, word in
                            if word.word.isEmpty {
                                Text(word.shown)
                            } else {
                                TappableWord(text: word.shown) { onLookUp(word.word) }
                            }
                        }
                    }
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.theme(.texto))
                    .padding(.trailing, firstLineInset)
                    Text(card.sentenceTranslation)
                        .font(.callout)
                        .foregroundStyle(Color.theme(.texto2))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if card.parts.isEmpty {
                firstLabel("La oración")
            }

            if !card.parts.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    if showsSentence { SectionLabel("Por partes") } else { firstLabel("Por partes") }
                    ForEach(Array(card.parts.enumerated()), id: \.offset) { _, part in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            TappableWord(text: part.english) { onLookUp(part.english) }
                                .foregroundStyle(Color.theme(.texto))
                            Text("· \(part.spanish)")
                                .foregroundStyle(Color.theme(.texto2))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.callout)
                    }
                }
            }
            grammar(card, unit: nil)
            saveButton(nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Una etiqueta que hace de primera línea: ocupa el alto de los botones que
    /// tiene al lado, para que lo de debajo no los toque.
    private func firstLabel(_ text: String) -> some View {
        SectionLabel(text).frame(minHeight: InlineLookupView.buttonSize)
    }

    // MARK: - Gramática

    @ViewBuilder
    private func grammar(_ card: LookupCard, unit: String?) -> some View {
        ForEach(Array(card.verbs.enumerated()), id: \.offset) { _, verb in
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(LookupCardText.verbTitle(verb, of: unit))
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Color.theme(.texto))
                    if verb.irregular { Badge("IRREGULAR") }
                }
                let tense = LookupCardText.tense(verb)
                if !tense.isEmpty {
                    Text(tense).font(.callout).foregroundStyle(Color.theme(.texto2))
                }
                let forms = LookupCardText.forms(verb)
                if !forms.isEmpty {
                    Text(forms).font(.figure(.caption)).foregroundStyle(Color.theme(.texto2))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        if !card.pattern.note.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                if !card.pattern.formula.isEmpty {
                    Text(card.pattern.formula)
                        .font(.figure(.callout, weight: .medium))
                        .foregroundStyle(Color.theme(.texto))
                }
                Text(card.pattern.note)
                    .font(.callout)
                    .foregroundStyle(Color.theme(.texto2))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        if !card.warning.isEmpty {
            Label(card.warning, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(Color.theme(.texto))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Guardar

    @ViewBuilder
    private func saveButton(_ index: Int?) -> some View {
        switch saveState(index) {
        case .notSaved:
            Button("Guardar") { onSave(index) }
                .buttonStyle(.outline)
                .help("Guardar en Para estudiar")
                .frame(maxWidth: index == nil ? .infinity : nil, alignment: .trailing)
        case .alreadySaved:
            Button("Ya guardada · añadir este ejemplo") { onSave(index) }
                .buttonStyle(.outline)
                .help("Suma esta oración a la que ya tienes en Para estudiar")
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .saved:
            Label("Guardada", systemImage: "checkmark")
                .font(.callout)
                .foregroundStyle(Color.theme(.bien))
                .frame(maxWidth: index == nil ? .infinity : nil, alignment: .trailing)
        }
    }
}

/// Una palabra o un trozo que se puede consultar: se subraya bajo el puntero.
private struct TappableWord: View {
    let text: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(text)
                .underline(isHovered)
                .multilineTextAlignment(.leading)
                // Un trozo largo baja de línea: cortado no se podría estudiar.
                .fixedSize(horizontal: false, vertical: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Consultar «\(text)»")
    }
}
