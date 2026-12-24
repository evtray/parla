import ParlaCore
import SwiftUI

/// El marco de las tarjetas que se pliegan (capturas y consultas): el recuadro,
/// la cabecera y, abierta, el contenido. Plegada es una línea con el título, un
/// resumen y la hora.
struct FoldingCard<Controls: View, Content: View>: View {
    let presentation: CardPresentation
    let title: String
    let dismissHelp: String
    let onDismiss: () -> Void
    /// Van a la derecha, solo con la tarjeta abierta.
    @ViewBuilder let controls: Controls
    @ViewBuilder let content: Content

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

    /// La franja de la izquierda pliega y despliega; los controles van aparte,
    /// fuera del gesto: el selector de vista es un control de AppKit y un toque
    /// suyo no debe plegar la tarjeta.
    private var header: some View {
        HStack(spacing: 8) {
            foldArea
            if presentation.isExpanded { controls }
            IconButton("xmark", help: dismissHelp, size: 24, action: onDismiss)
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

    private var time: some View {
        Text(presentation.date.formatted(date: .omitted, time: .shortened))
            .font(.figure(.caption))
            .foregroundStyle(Color.theme(.texto3))
            .fixedSize()
    }
}
