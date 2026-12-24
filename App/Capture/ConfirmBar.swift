import ParlaCore
import SwiftUI

/// La barra que acompaña al recuadro elegido: nada se envía hasta pulsar
/// «Traducir» o Enter. Sólida como el panel, con su borde `lineaFuerte`.
struct ConfirmBar: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ThemeRadius.recuadro)
        HStack(spacing: 10) {
            Button("Traducir ↩", action: onConfirm)
                .buttonStyle(.primary)
            Button("Cancelar esc", action: onCancel)
                .buttonStyle(.outline)
            Text("· arrastra para rehacer")
                .foregroundStyle(Color.theme(.texto2))
        }
        .font(.callout)
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.theme(.fondo), in: shape)
        .overlay(shape.strokeBorder(Color.theme(.lineaFuerte), lineWidth: 1))
    }
}
