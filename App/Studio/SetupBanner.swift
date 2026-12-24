import SwiftUI
import ParlaCore

/// Lo que falta, en una franja del tema debajo de la barra de Estudio. No aparece si no falta nada.
struct SetupBanner: View {
    let setup: SetupMonitor
    let onEnterKey: () -> Void

    var body: some View {
        if !setup.status.isComplete {
            Banner(systemImage: "exclamationmark.circle") {
                VStack(alignment: .leading, spacing: 10) {
                    Text(setup.status.issues.count == 1
                         ? "Falta una cosa para usar todos los modos"
                         : "Faltan \(setup.status.issues.count) cosas para usar todos los modos")
                        .font(.callout.weight(.semibold))
                    ForEach(setup.status.issues) { issue in
                        SetupIssueRow(issue: issue, setup: setup, onEnterKey: onEnterKey)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color.theme(.linea))
                    .frame(height: 1)
            }
        }
    }
}
