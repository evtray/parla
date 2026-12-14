import SwiftUI
import ParlaCore

/// Un pendiente con su arreglo. La misma fila en el panel, el menú emergente,
/// Estudio y la bienvenida.
struct SetupIssueRow: View {
    let issue: SetupIssue
    let setup: SetupMonitor
    /// La clave se escribe en Ajustes de Estudio: quien muestra la fila sabe
    /// cómo llegar.
    let onEnterKey: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            // Un pendiente es un aviso, no un error: su ícono en `texto2` (spec §8.3). `SetupIssue` no trae gravedad.
            Image(systemName: issue.item.symbol)
                .foregroundStyle(Color.theme(.texto2))
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 4) {
                Text(issue.item.title)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Color.theme(.texto))
                Text(issue.reason)
                    .font(.caption)
                    .foregroundStyle(Color.theme(.texto2))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    if let title = issue.fix.buttonTitle {
                        Button(title, action: act).buttonStyle(.outline)
                    }
                    if issue.fix == .openScreenRecordingSettingsOrRelaunch {
                        Button("Reabrir Parla") { setup.relaunch() }.buttonStyle(.outline)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func act() {
        if issue.fix == .enterAPIKey {
            onEnterKey()
        } else {
            Task { await setup.perform(issue.fix) }
        }
    }
}
