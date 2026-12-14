import ParlaCore
import SwiftUI

/// La hoja que crea un cuaderno (con `nil`) o edita su nombre y su «De qué trata». «De qué trata» no es adorno:
/// la lectura en vivo se lo manda al modelo (`NotebookStore.context`).
struct NotebookEditorSheet: View {
    let notebook: Notebook?
    let store: NotebookStore
    let onDone: () -> Void

    @State private var name: String
    @State private var about: String

    init(notebook: Notebook?, store: NotebookStore, onDone: @escaping () -> Void) {
        self.notebook = notebook
        self.store = store
        self.onDone = onDone
        _name = State(initialValue: notebook?.name ?? "")
        _about = State(initialValue: notebook?.about ?? "")
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(notebook == nil ? "Nuevo cuaderno" : "Editar cuaderno")
                .font(.headline)
                .foregroundStyle(Color.theme(.texto))
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("Nombre")
                TextField("Nombre", text: $name,
                          prompt: Text("Ej.: AFK Journey").foregroundStyle(Color.theme(.texto3)))
                    .themeField()
            }
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("De qué trata")
                TextField("De qué trata", text: $about,
                          prompt: Text("Ej.: RPG de fantasía; Maren es la capitana…")
                              .foregroundStyle(Color.theme(.texto3)),
                          axis: .vertical)
                    .lineLimit(2...4)
                    .themeField()
            }
            HStack(spacing: 8) {
                Spacer()
                Button("Cancelar", action: onDone)
                    .buttonStyle(.outline)
                    .keyboardShortcut(.cancelAction)
                Button(notebook == nil ? "Crear" : "Guardar", action: save)
                    .buttonStyle(.primary)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmedName.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 380)
        .background(Color.theme(.fondo))
    }

    private func save() {
        let name = trimmedName
        guard !name.isEmpty else { return }
        let about = about.trimmingCharacters(in: .whitespacesAndNewlines)
        if let id = notebook?.id {
            Task { await store.updateNotebook(id, name: name, about: about) }
        } else {
            Task { _ = await store.createNotebook(name: name, about: about) }
        }
        onDone()
    }
}

private extension View {
    /// Un campo del tema: fondo `campo` y borde fino `linea`, sin el anillo azul del sistema.
    func themeField() -> some View {
        let shape = RoundedRectangle(cornerRadius: ThemeRadius.aviso)
        return textFieldStyle(.plain)
            .font(.callout)
            .foregroundStyle(Color.theme(.texto))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.theme(.campo), in: shape)
            .overlay(shape.strokeBorder(Color.theme(.linea), lineWidth: 1))
    }
}
