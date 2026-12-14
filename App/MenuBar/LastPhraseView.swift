import SwiftUI

struct LastPhraseView: View {
    let card: StoredCard
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Última frase")
                    .font(.caption)
                    .foregroundStyle(Color.theme(.texto3))
                Text(card.plainEnglishText)
                    .font(.body)
                    .foregroundStyle(Color.theme(.texto))
                    .lineLimit(2)
                if !card.plainOtherText.isEmpty {
                    Text(card.plainOtherText)
                        .font(.callout)
                        .foregroundStyle(Color.theme(.texto2))
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Abrir en Estudio")
    }
}
