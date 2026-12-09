import SwiftUI

/// La barra que acompaña al recuadro elegido: nada se envía hasta pulsar
/// «Traducir» o Enter.
struct ConfirmBar: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button("Traducir ↩", action: onConfirm)
                .buttonStyle(.borderedProminent)
            Button("Cancelar esc", action: onCancel)
                .buttonStyle(.borderless)
            Text("· arrastra para rehacer")
                .foregroundStyle(.secondary)
        }
        .font(.callout)
        .controlSize(.small)
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
        }
    }
}
