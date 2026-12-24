import SwiftUI
import ParlaCore

/// La libreta: el texto a la izquierda, los errores a la derecha y los botones abajo.
struct PadView: View {
    @Bindable var model: PadModel
    let openSettings: () -> Void
    let openHistory: () -> Void
    @State private var confirmingNew = false

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                VStack(spacing: 0) {
                    ContextField(model: model)
                    Rectangle().fill(Color.theme(.linea)).frame(height: 1)
                    PadTextView(model: model)
                }
                .frame(minWidth: 320, minHeight: 220)
                .background(Color.theme(.campo))
                ErrorList(model: model)
                    .frame(minWidth: 240, idealWidth: 280, maxWidth: 380)
                    .background(Color.theme(.fondo))
            }
            Rectangle().fill(Color.theme(.linea)).frame(height: 1)
            bottomBar
        }
        .frame(minWidth: 620, minHeight: 320)
        .background(Color.theme(.fondo))
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            Button { Task { await model.review() } } label: {
                HStack(spacing: 6) {
                    if model.status == .reviewing { ProgressView().controlSize(.small) }
                    Text(model.status == .reviewing ? "Revisando…" : "Revisar")
                }
            }
            .buttonStyle(.primary)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(model.status == .reviewing || model.isEmpty)
            Button("Corrígelo ya") { Task { await model.fixAll() } }
                .buttonStyle(.outline)
                .disabled(model.status == .reviewing || model.isEmpty)
            Button("Copiar") { model.copy() }
                .buttonStyle(.outline)
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(model.isEmpty)
            Button("Nueva") {
                if model.hasUnsavedDraft { confirmingNew = true } else { model.newNote() }
            }
            .buttonStyle(.outline)
            .keyboardShortcut("n", modifiers: .command)
            .confirmationDialog("¿Descartar esta nota?", isPresented: $confirmingNew) {
                Button("Descartar", role: .destructive) { model.newNote() }
            } message: {
                Text("No la revisaste ni la copiaste, así que no queda en el historial.")
            }
            Spacer()
            statusView
            IconButton("clock", help: "Notas anteriores", size: 28, action: openHistory)
        }
        .padding(10)
    }

    @ViewBuilder private var statusView: some View {
        switch model.status {
        case .reviewing:
            Text("Revisando…").foregroundStyle(Color.theme(.texto2))
        case .failed(let message):
            HStack(spacing: 6) {
                Text(message).foregroundStyle(Color.theme(.peligro)).lineLimit(2)
                if message.contains("Ajustes") {
                    Button("Abrir Ajustes", action: openSettings).buttonStyle(.outline)
                }
            }
        case .idle:
            if model.copied {
                Text("Copiado").foregroundStyle(Color.theme(.texto2))
            } else if model.session.reviews > 0 {
                let pending = model.session.errors.filter { $0.state == .pending }.count
                Text(pending == 0 ? "Sin errores pendientes" : "Pendientes: \(pending)")
                    .foregroundStyle(Color.theme(.texto2))
            }
        }
    }
}

/// Una línea opcional sobre el texto: a quién va y qué quiere decir. Viaja
/// con el texto al revisar; con un contexto formal, Claude marca lo informal.
private struct ContextField: View {
    @Bindable var model: PadModel

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "person.wave.2")
                .foregroundStyle(Color.theme(.texto3))
                .help("Claude lo usa para entender el mensaje. Si pides un tono formal, marca lo demasiado informal.")
            TextField("Contexto (opcional): a quién va y qué quieres decir", text: $model.context)
                .textFieldStyle(.plain)
                .foregroundStyle(Color.theme(.texto))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

/// Un error por fila, en el orden del texto.
private struct ErrorList: View {
    @Bindable var model: PadModel

    var body: some View {
        if model.status == .reviewing {
            VStack(spacing: 10) {
                ProgressView().controlSize(.large)
                Text("Claude está revisando…").foregroundStyle(Color.theme(.texto2))
                Text("Puedes seguir escribiendo.").font(.caption).foregroundStyle(Color.theme(.texto3))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.session.reviews == 0 {
            VStack(alignment: .leading, spacing: 6) {
                Text("Escribe y pulsa «Revisar»").foregroundStyle(Color.theme(.texto))
                Text("Cada error lleva una pista. Intenta arreglarlo tú; luego verás el porqué.")
                    .font(.callout).foregroundStyle(Color.theme(.texto3))
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else if model.orderedErrors.isEmpty {
            EmptyLine("Claude no encontró nada que corregir.")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            // Filas del tema y no `List(selection:)`: la selección del sistema
            // pinta un gris claro bajo texto blanco en modo oscuro.
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.orderedErrors) { error in
                            ErrorRow(error: error, model: model)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .selectableRow(isSelected: error.id == model.selectedErrorID)
                                .onTapGesture { model.selectedErrorID = error.id }
                                .id(error.id)
                        }
                    }
                }
                .onChange(of: model.selectedErrorID) { _, id in
                    if let id { withAnimation { proxy.scrollTo(id) } }
                }
            }
        }
    }
}

private struct ErrorRow: View {
    let error: NoteError
    let model: PadModel

    private var isWord: Bool {
        !error.fragmento.trimmingCharacters(in: .whitespacesAndNewlines).contains(where: \.isWhitespace)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle().fill(Color(nsColor: error.categoria.color)).frame(width: 8, height: 8)
                Text(error.categoria.title).font(.caption).foregroundStyle(Color.theme(.texto2))
                Spacer()
                stateBadge
            }
            switch error.state {
            case .pending:
                Text(error.pista).foregroundStyle(Color.theme(.texto))
                if error.overlaps {
                    Text("En «\(error.fragmento)». Va sin marca porque se cruza con otra: arregla esa primero.")
                        .font(.caption).rowSecondaryText()
                } else if error.range == nil {
                    Text("No lo encontré en el texto: «\(error.fragmento)»")
                        .font(.caption).rowSecondaryText()
                }
                if error.attempted {
                    Text("Todavía no coincide. Prueba otra vez.")
                        .font(.caption).foregroundStyle(Color.theme(.peligro))
                }
                HStack {
                    Button("Ver respuesta") { model.reveal(error.id) }
                    if error.attempted { Button("Lo tenía bien") { model.hadItRight(error.id) } }
                    Menu("No es error") {
                        Button("Solo esta vez") { model.notAnError(error.id, addTo: nil) }
                        if isWord {
                            Button("Añadir al diccionario") { model.notAnError(error.id, addTo: .dictionary) }
                            Button("Añadir a informal") { model.notAnError(error.id, addTo: .informal) }
                        }
                    }
                    .fixedSize()
                }
                .buttonStyle(.outline)
                .controlSize(.small)
            case .fixedByHim, .revealed:
                Text("«\(error.fragmento)» → «\(error.correccion)»").foregroundStyle(Color.theme(.texto))
                Text(error.porque).font(.callout).foregroundStyle(Color.theme(.texto2))
            case .notAnError:
                Text("«\(error.fragmento)»").rowSecondaryText().strikethrough()
            }
        }
    }

    @ViewBuilder private var stateBadge: some View {
        switch error.state {
        case .fixedByHim: Badge("LO ARREGLASTE", tone: .good)
        case .revealed: Badge("VISTO")
        case .notAnError: Badge("NO ERA ERROR")
        case .pending: EmptyView()
        }
    }
}
