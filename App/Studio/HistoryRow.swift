import SwiftUI

/// Una frase en la lista del historial: el inglés (hasta dos líneas), una línea gris con el otro texto y la fecha, y
/// a la derecha la insignia del origen y la estrella si es favorita. Lo demás está en el detalle.
struct HistoryRow: View {
    let card: StoredCard
    let isSelected: Bool

    /// En una sola tira: una captura trae saltos de línea y la fila enseña lo que quepa.
    private func flat(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: " ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Group {
                    if card.plainEnglishText.isEmpty {
                        Text("(sin traducción)").foregroundStyle(Color.theme(.texto3))
                    } else {
                        Text(flat(card.plainEnglishText)).foregroundStyle(Color.theme(.texto))
                    }
                }
                .font(.system(.body).weight(.medium))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Text(flat(card.plainOtherText))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(HistoryDetailHeader.rowDate(card.createdAt))
                        .font(.figure(.caption))
                        .lineLimit(1)
                        .fixedSize()
                }
                .font(.callout)
                .foregroundStyle(Color.theme(.texto3))
            }
            VStack(alignment: .trailing, spacing: 6) {
                Badge(HistoryDetailHeader.badge(origin: card.origin))
                if card.isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(Color.theme(.texto2))
                        .accessibilityLabel("Favorita")
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .selectableRow(isSelected: isSelected)
    }
}
