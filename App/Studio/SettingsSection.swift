import AppKit
import CoreAudio
import SwiftUI
import ParlaCore
import KeyboardShortcuts

struct SettingsSection: View {
    @Bindable var state: AppState
    @State private var keyEntry = APIKeyEntry()
    /// Se pregunta sin leer la clave: el Llavero no pide contraseña.
    @State private var hasKey = false

    private var systemInputLabel: String {
        state.audioDevices.defaultInputName.map { "El del sistema (\($0))" }
            ?? "El del sistema"
    }

    /// El UID guardado, si su dispositivo ya no está entre los conectados.
    private var missingInputUID: String? {
        guard let uid = state.inputDeviceUID,
              !state.audioDevices.inputs.contains(where: { $0.uid == uid })
        else { return nil }
        return uid
    }

    /// La salida no se guarda: es la del sistema, y se lee y se escribe ahí.
    private var systemOutput: Binding<AudioDeviceID?> {
        Binding(get: { state.audioDevices.defaultOutputID },
                set: { if let id = $0 { state.audioDevices.selectOutput(id) } })
    }

    /// Accesibilidad › las voces que leen («Read & Speak» en macOS 27, antes
    /// «Contenido leído»): comprobado con `open` que abre ese panel.
    private static let spokenContentURL = URL(
        string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent")!

    /// Un selector de voz con «Automática» y su botón «Probar». Una voz guardada
    /// que ya no está se ve como «Automática», que es lo que suena.
    private func voicePicker(language: String) -> some View {
        let options = state.voiceOptions(for: language)
        let selection = Binding<String?>(
            get: {
                state.voiceIDs[language].flatMap { id in
                    options.contains { $0.identifier == id } ? id : nil
                }
            },
            set: { state.setVoiceID($0, for: language) })
        return HStack {
            Picker("Voz", selection: selection) {
                Text("Automática").tag(String?.none)
                ForEach(options, id: \.identifier) { voice in
                    Text(VoiceCatalog.label(for: voice)).tag(Optional(voice.identifier))
                }
            }
            .labelsHidden()
            .frame(width: 240)
            Button("Probar") { state.previewVoice(language: language) }
                .buttonStyle(.outline)
        }
    }

    // MARK: - Piezas del layout

    /// Un recuadro del tema con su etiqueta de sección.
    private func group<Content: View>(_ title: String,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .box()
    }

    /// «Etiqueta (120 pt) | control».
    private func row<Content: View>(_ label: String,
                                    @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .foregroundStyle(Color.theme(.texto2))
                .frame(width: 120, alignment: .leading)
            content()
            Spacer(minLength: 0)
        }
    }

    private func help(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.theme(.texto3))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func voiceRow(_ title: String, language: String) -> some View {
        row(title) { voicePicker(language: language) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                group("Clave de la API de Anthropic") {
                    SecureField("Clave", text: $keyEntry.text,
                                prompt: Text(hasKey ? "Guardada; pega otra para cambiarla" : "sk-ant-…"))
                        .labelsHidden()
                        .themedField()
                        .onSubmit(saveKey)
                    HStack {
                        Button("Guardar", action: saveKey)
                            .buttonStyle(.primary)
                        if keyEntry.isChecking { ProgressView().controlSize(.small) }
                    }
                    if let outcome = keyEntry.outcome {
                        Text(outcome.message).font(.caption).foregroundStyle(Color.theme(outcome.messageTone))
                    }
                    help("Se guarda en el Llavero de macOS, nunca en un archivo.")
                }
                group("Modelo") {
                    row("Traducir con") {
                        Picker("Traducir con", selection: $state.model) {
                            ForEach(ClaudeModel.allCases) { model in
                                Text(model.label).tag(model)
                            }
                        }
                        .labelsHidden()
                    }
                    help(state.model.detail)
                }
                group("Lectura en vivo") {
                    row("Modelo") {
                        Picker("Modelo para la lectura en vivo", selection: Bindable(state.live).model) {
                            ForEach(ClaudeModel.allCases) { model in
                                Text(model.label).tag(model)
                            }
                        }
                        .labelsHidden()
                    }
                    help(state.live.model.detail)
                    row("Ver la traducción") {
                        Picker("Ver la traducción", selection: Bindable(state.live).display) {
                            ForEach(LiveDisplay.allCases, id: \.self) { display in
                                Text(display.label).tag(display)
                            }
                        }
                        .pickerStyle(.radioGroup)
                        .labelsHidden()
                    }
                }
                group("Cuándo traducir") {
                    Picker("Cuándo traducir", selection: $state.mode) {
                        ForEach(TranslationMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                    help(state.mode.detail)
                }
                group("Audio") {
                    row("Micrófono") {
                        Picker("Micrófono", selection: $state.inputDeviceUID) {
                            Text(systemInputLabel).tag(String?.none)
                            ForEach(state.audioDevices.inputs) { device in
                                Text(device.name).tag(String?.some(device.uid))
                            }
                            // Sin esta fila, un micro guardado y desenchufado deja el
                            // selector en blanco y sin forma de saber qué pasa.
                            if let missing = missingInputUID {
                                Text("Micrófono no conectado").tag(String?.some(missing))
                            }
                        }
                        .labelsHidden()
                    }
                    row("Salida del sistema") {
                        Picker("Salida del sistema", selection: systemOutput) {
                            ForEach(state.audioDevices.outputs) { device in
                                Text(device.name).tag(AudioDeviceID?.some(device.id))
                            }
                        }
                        .labelsHidden()
                    }
                    help("El micrófono vale para la próxima vez que enciendas la escucha. "
                         + "La salida cambia la de todo el Mac, igual que Ajustes del "
                         + "Sistema › Sonido.")
                }
                group("Voz") {
                    voiceRow("Inglés", language: "en")
                    voiceRow("Español (subtítulos)", language: "es")
                    help("Las voces premium y mejoradas suenan más naturales. Se descargan "
                         + "gratis en Ajustes del Sistema › Accesibilidad, en el apartado "
                         + "de las voces que leen.")
                    Button("Descargar más voces…") { NSWorkspace.shared.open(Self.spokenContentURL) }
                        .buttonStyle(.outline)
                }
                group("Subtítulos") {
                    Toggle("Leer la traducción en voz alta", isOn: $state.readsSubtitlesAloud)
                }
                LibretaSettings(libreta: state.libreta)
                group("Atajo") {
                    KeyboardShortcuts.Recorder("Encender y apagar la escucha:",
                                              name: .toggleListening)
                    KeyboardShortcuts.Recorder("Capturar pantalla:", name: .captureScreen)
                    KeyboardShortcuts.Recorder("Consultar la selección:", name: .lookUpSelection)
                    KeyboardShortcuts.Recorder("Mostrar u ocultar subtítulos:", name: .toggleSubtitles)
                    KeyboardShortcuts.Recorder("Lectura en vivo:", name: .toggleLiveReading)
                    KeyboardShortcuts.Recorder("Leer ahora:", name: .readLiveNow)
                    KeyboardShortcuts.Recorder("Abrir la libreta:", name: .toggleLibreta)
                }
                group("Bienvenida") {
                    Button("Ver la bienvenida otra vez") { state.windows.showWelcome() }
                        .buttonStyle(.outline)
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.horizontal, 34)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(Color.theme(.fondo))
        .onAppear {
            hasKey = KeychainStore.shared.hasAPIKey
            state.audioDevices.start()
        }
    }

    private func saveKey() {
        Task {
            await keyEntry.submit()
            hasKey = KeychainStore.shared.hasAPIKey
            state.setup.refreshNow()
        }
    }
}
