import SwiftUI
import ParlaCore

/// Lo que se ha oído y todavía no se ha mandado. Es la única forma de saber
/// que la app te está escuchando cuando no salen tarjetas.
struct QueueView: View {
    let utterances: [Utterance]
    let total: Int
    let isSending: Bool
    let error: String?
    let onSend: () -> Void
    let onDiscard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(total == 1 ? "1 frase en cola" : "\(total) frases en cola")

            VStack(alignment: .leading, spacing: 4) {
                ForEach(utterances) { utterance in
                    Text("• \(utterance.text)")
                        .font(.callout)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundStyle(Color.theme(.texto2))
                }
                if total > utterances.count {
                    Text("y \(total - utterances.count) más")
                        .font(.caption)
                        .foregroundStyle(Color.theme(.texto3))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(Color.theme(.texto2))
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                // La acción principal del panel. El indicador va fuera de la
                // píldora: el del sistema no toma el color de su letra.
                Button(isSending ? "Traduciendo…" : "Traducir (\(total))", action: onSend)
                    .buttonStyle(.primary)
                    .disabled(isSending)
                if isSending {
                    ProgressView().controlSize(.small)
                }

                Button("Descartar", action: onDiscard)
                    .buttonStyle(.outline)
                    .disabled(isSending)
            }
        }
        .padding(14)
        .box(radius: ThemeRadius.tarjeta)
    }
}

/// Los patrones del lote entero. Va arriba de las tarjetas porque es lo que
/// no se puede ver mirándolas de una en una.
struct SummaryView: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Patrones de esta sesión", systemImage: "chart.line.uptrend.xyaxis")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.theme(.texto2))

            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("•")
                    Text(line).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .box(radius: ThemeRadius.tarjeta)
    }
}
