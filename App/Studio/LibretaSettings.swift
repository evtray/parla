import SwiftData
import SwiftUI

/// Ajustes › Libreta: el diccionario, lo informal y borrar lo de la libreta.
struct LibretaSettings: View {
    @Bindable var libreta: Libreta
    @State private var newWord = ""
    @State private var confirmingDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("Libreta")

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Revisar con").foregroundStyle(Color.theme(.texto2)).frame(width: 120, alignment: .leading)
                Picker("Modelo de la libreta", selection: $libreta.reviewModel) {
                    ForEach(ClaudeModel.allCases) { model in
                        Text(model.label).tag(model)
                    }
                }
                .labelsHidden()
                .fixedSize()
                Spacer(minLength: 0)
            }
            hint(libreta.reviewModel.detail + " Haiku se salta faltas claras: para la libreta, mejor Opus.")

            Text("Diccionario").foregroundStyle(Color.theme(.texto2))
            if libreta.dictionary.isEmpty {
                hint("Vacío. Con «Añadir al diccionario» en una marca, esa palabra deja de marcarse.")
            }
            ForEach(libreta.dictionary.sorted(), id: \.self) { word in
                wordRow(word) { libreta.removeFromDictionary(word) }
            }

            Text("Informal aceptado").foregroundStyle(Color.theme(.texto2)).padding(.top, 6)
            ForEach(libreta.acceptedInformal, id: \.self) { word in
                wordRow(word) { libreta.acceptedInformal.removeAll { $0 == word } }
            }
            HStack {
                TextField("Añadir palabra", text: $newWord)
                    .themedField()
                    .onSubmit(addWord)
                Button("Añadir", action: addWord)
                    .buttonStyle(.outline)
                    .disabled(newWord.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            hint("Estas palabras no son error aunque el corrector o Claude las marquen.")

            Button("Borrar las notas de la libreta…", role: .destructive) { confirmingDelete = true }
                .buttonStyle(.outline)
                .padding(.top, 6)
            hint("Borra las notas, sus errores y el diccionario. El historial y los cuadernos de Parla no se tocan.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .box()
        .confirmationDialog("¿Borrar las notas de la libreta?", isPresented: $confirmingDelete) {
            Button("Borrar", role: .destructive) { libreta.deleteAll() }
        } message: {
            Text("No se puede deshacer.")
        }
    }

    private func wordRow(_ word: String, remove: @escaping () -> Void) -> some View {
        HStack {
            Text(word).foregroundStyle(Color.theme(.texto))
            Spacer()
            Button("Quitar", action: remove).buttonStyle(.outline).controlSize(.small)
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.theme(.texto3))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func addWord() {
        let word = newWord.trimmingCharacters(in: .whitespaces).lowercased()
        guard !word.isEmpty else { return }
        if !libreta.acceptedInformal.contains(word) { libreta.acceptedInformal.append(word) }
        newWord = ""
    }
}
