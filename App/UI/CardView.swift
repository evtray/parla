import SwiftUI
import ParlaCore

struct CardView: View {
    let presentation: CardPresentation
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Lo dicho en español, en el gris más tenue: lo que se estudia es el inglés.
            Text("«\(presentation.utterance?.text ?? "")»")
                .font(.caption)
                .foregroundStyle(Color.theme(.texto3))
                .frame(maxWidth: .infinity, alignment: .leading)

            switch presentation.state {
            case .pending:            CardSkeleton()
            case .ready(let card):    ready(card)
            case .failed(let error):  failed(error)
            // Una tarjeta de voz nunca recibe una de captura ni de consulta.
            case .readyCapture, .readyLookup: EmptyView()
            }
        }
        .padding(14)
        .box(radius: ThemeRadius.tarjeta)
    }

    private func ready(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(card.english)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.theme(.texto))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            WhyList(lines: card.why)

            if !card.vocab.isEmpty { VocabChips(vocab: card.vocab) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func failed(_ error: ExplainerError) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(error.readableMessage).font(.callout).foregroundStyle(Color.theme(.texto2))
            if error.allowsRetry {
                Button("Reintentar", action: onRetry).buttonStyle(.outline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
