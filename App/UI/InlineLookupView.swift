import ParlaCore
import SwiftUI

/// El hueco debajo de un texto en inglés: vacío, o con la consulta que se hizo ahí.
struct InlineLookupSlot: View {
    let lookup: InlineLookup
    let place: InlineLookup.Place
    /// El texto de encima, si su traducción también está a la vista.
    var translated: String?

    /// Con una sola oración ya traducida, repetirla en la consulta sobra.
    var showsSentence: Bool {
        translated.map { Interlinear.sentences($0).count > 1 } ?? true
    }

    var body: some View {
        if let shown = lookup.shown, shown.place == place {
            InlineLookupView(lookup: lookup, shown: shown, showsSentence: showsSentence)
                .transition(.opacity)
        }
    }
}

/// Una consulta debajo de la oración donde se hizo doble clic: lo mismo que la
/// tarjeta del panel, sin su cabecera.
struct InlineLookupView: View {
    let lookup: InlineLookup
    let shown: InlineLookup.Shown
    let showsSentence: Bool
    @Environment(\.revealInScroll) private var reveal
    @State private var isOnScreen = true

    static let buttonSize: CGFloat = 24
    /// Los dos botones y su aire.
    private static let buttonsWidth: CGFloat = 2 * buttonSize + 12

    var body: some View {
        content
            .frame(maxWidth: .infinity, minHeight: Self.buttonSize, alignment: .topLeading)
            .overlay(alignment: .topTrailing) { buttons }
            .padding(10)
            .box(radius: ThemeRadius.aviso, fill: .fondo)
            // Dentro hay palabras que se pulsan: seleccionarlas les quitaría el clic.
            .textSelection(.disabled)
            .id(ObjectIdentifier(lookup))
            .onScrollVisibilityChange(threshold: 0.01) { isOnScreen = $0 }
            // Al salir y al crecer con la respuesta; si se siguió leyendo más
            // abajo mientras llegaba, el texto no salta.
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { _ in
                if isOnScreen { reveal(ObjectIdentifier(lookup)) }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch shown.content {
        case .notice(let text):
            Text(text)
                .font(.callout)
                .foregroundStyle(Color.theme(.texto2))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.trailing, Self.buttonsWidth)
        case .card(let card):
            VStack(alignment: .leading, spacing: 8) {
                LookupContent(presentation: card,
                              saveState: { lookup.state.saveState(for: card, meaningIndex: $0) },
                              onSave: { lookup.state.save(card, meaningIndex: $0) },
                              onLookUp: { lookup.lookUp($0, context: card.lookup?.selection, at: shown.place) },
                              onRetry: { lookup.state.retry(card) },
                              firstLineInset: Self.buttonsWidth,
                              showsSentence: showsSentence)
                // En Estudio, el aviso del panel no se ve.
                if lookup.state.setupError == AppState.saveFailed {
                    Text(AppState.saveFailed)
                        .font(.callout)
                        .foregroundStyle(Color.theme(.peligro))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var buttons: some View {
        HStack(spacing: 6) {
            if case .card(let card) = shown.content, let explained = card.explainedLookup {
                IconButton("speaker.wave.2", help: "Escuchar en inglés", size: Self.buttonSize) {
                    lookup.state.say(explained.unit)
                }
            }
            IconButton("xmark", help: "Cerrar", size: Self.buttonSize) { lookup.close() }
        }
    }
}
