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
    private func voicePicker(_ title: String, language: String) -> some View {
        let options = state.voiceOptions(for: language)
        let selection = Binding<String?>(
            get: {
                state.voiceIDs[language].flatMap { id in
                    options.contains { $0.identifier == id } ? id : nil
                }
            },
            set: { state.setVoiceID($0, for: language) })
        return HStack {
            Picker(title, selection: selection) {
                Text("Automática").tag(String?.none)
                ForEach(options, id: \.identifier) { voice in
                    Text(VoiceCatalog.label(for: voice)).tag(Optional(voice.identifier))
                }
            }
            Button("Probar") { state.previewVoice(language: language) }
        }
    }

    var body: some View {
        Form {
            Section("Clave de la API de Anthropic") {
                SecureField("Clave", text: $keyEntry.text,
                            prompt: Text(hasKey ? "Guardada; pega otra para cambiarla" : "sk-ant-…"))
                    .onSubmit(saveKey)
                HStack {
                    Button("Guardar", action: saveKey)
                    if keyEntry.isChecking { ProgressView().controlSize(.small) }
                }
                if let message = keyEntry.message {
                    Text(message).font(.caption)
                }
                Text("Se guarda en el Llavero de macOS, nunca en un archivo.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Modelo") {
                Picker("Traducir con", selection: $state.model) {
                    ForEach(ClaudeModel.allCases) { model in
                        Text(model.label).tag(model)
                    }
                }
                Text(state.model.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section("Lectura en vivo") {
                Picker("Modelo para la lectura en vivo", selection: Bindable(state.live).model) {
                    ForEach(ClaudeModel.allCases) { model in
                        Text(model.label).tag(model)
                    }
                }
                Text(state.live.model.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Picker("Ver la traducción", selection: Bindable(state.live).display) {
                    ForEach(LiveDisplay.allCases, id: \.self) { display in
                        Text(display.label).tag(display)
                    }
                }
                .pickerStyle(.radioGroup)
            }
            Section("Cuándo traducir") {
                Picker("", selection: $state.mode) {
                    ForEach(TranslationMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
                Text(state.mode.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section("Audio") {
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
                Picker("Salida del sistema", selection: systemOutput) {
                    ForEach(state.audioDevices.outputs) { device in
                        Text(device.name).tag(AudioDeviceID?.some(device.id))
                    }
                }
                Text("El micrófono vale para la próxima vez que enciendas la escucha. "
                     + "La salida cambia la de todo el Mac, igual que Ajustes del "
                     + "Sistema › Sonido.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section("Voz") {
                voicePicker("Inglés", language: "en")
                voicePicker("Español (subtítulos)", language: "es")
                Text("Las voces premium y mejoradas suenan más naturales. Se descargan "
                     + "gratis en Ajustes del Sistema › Accesibilidad, en el apartado "
                     + "de las voces que leen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Descargar más voces…") { NSWorkspace.shared.open(Self.spokenContentURL) }
            }
            Section("Subtítulos") {
                Toggle("Leer la traducción en voz alta", isOn: $state.readsSubtitlesAloud)
            }
            Section("Atajo") {
                KeyboardShortcuts.Recorder("Encender y apagar la escucha:",
                                          name: .toggleListening)
                KeyboardShortcuts.Recorder("Capturar pantalla:", name: .captureScreen)
                KeyboardShortcuts.Recorder("Mostrar u ocultar subtítulos:", name: .toggleSubtitles)
                KeyboardShortcuts.Recorder("Lectura en vivo:", name: .toggleLiveReading)
                KeyboardShortcuts.Recorder("Leer ahora:", name: .readLiveNow)
            }
            Section("Bienvenida") {
                Button("Ver la bienvenida otra vez") { state.windows.showWelcome() }
            }
        }
        .formStyle(.grouped)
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
