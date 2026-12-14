import ParlaCore
import SwiftUI

/// La ventana «Escuchar»: el texto arriba y los controles abajo.
struct ListeningView: View {
    @Bindable var state: AppState

    private var player: ListeningPlayer { state.listening }

    var body: some View {
        VStack(spacing: 0) {
            ListeningTextView(
                text: player.script.text,
                currentWord: player.currentWord,
                selection: player.selection,
                onClick: { player.play(from: $0) },
                onSelect: { player.playSelection($0) },
                onCommand: { command in
                    switch command {
                    case .playPause: player.togglePlayPause()
                    case .previous: player.previous()
                    case .next: player.next()
                    }
                })
            Divider()
            controls
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
        }
        .frame(minWidth: 440, minHeight: 240)
    }

    private var controls: some View {
        HStack(spacing: 16) {
            control("backward.fill", label: "Oración anterior") { player.previous() }
            control(player.status == .playing ? "pause.fill" : "play.fill",
                    label: player.status == .playing ? "Pausa" : "Reproducir") {
                player.togglePlayPause()
            }
            control("forward.fill", label: "Oración siguiente") { player.next() }
            Button { player.isRepeating.toggle() } label: {
                Image(systemName: "repeat")
                    .font(.title3)
                    .foregroundStyle(player.isRepeating ? Color.theme(.texto) : .secondary)
            }
            .buttonStyle(.borderless)
            .help("Repetir")
            .accessibilityLabel("Repetir")
            .accessibilityValue(player.isRepeating ? "Encendido" : "Apagado")

            Spacer()

            Menu(player.speed.label) {
                ForEach(ListeningSpeed.allCases) { speed in
                    Button(speed.label) { player.speed = speed }
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Velocidad")
            .accessibilityLabel("Velocidad")

            Picker("Voz", selection: voice) {
                Text("Automática").tag(String?.none)
                ForEach(voiceOptions, id: \.identifier) { option in
                    Text(VoiceCatalog.label(for: option)).tag(Optional(option.identifier))
                }
            }
            .labelsHidden()
            .fixedSize()
            .help("Voz")
            .accessibilityLabel("Voz")
        }
    }

    private var voiceOptions: [Speaker.VoiceOption] {
        state.voiceOptions(for: player.language)
    }

    /// La misma preferencia que en Ajustes, guardada en el idioma del texto.
    /// Una voz guardada que ya no está se ve como «Automática», que es lo que suena.
    private var voice: Binding<String?> {
        Binding(
            get: {
                state.voiceIDs[player.language].flatMap { id in
                    voiceOptions.contains { $0.identifier == id } ? id : nil
                }
            },
            set: { state.setVoiceID($0, for: player.language) })
    }

    private func control(_ systemImage: String, label: String,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage).font(.title3)
        }
        .buttonStyle(.borderless)
        .help(label)
        .accessibilityLabel(label)
    }
}
